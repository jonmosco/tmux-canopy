// Observational OpenCode adapter. Copy to ~/.config/opencode/plugins/ and set the reporter path.
// Reports lifecycle state only. Never approves a permission, blocks a tool, or rewrites a prompt.
import { spawn } from 'node:child_process';
import { once } from 'node:events';

const reporter = '/absolute/path/to/tmux-canopy/scripts/agent-hook';
const types = new Set([
  'session.created', 'session.updated', 'session.deleted', 'session.status', 'session.idle', 'session.error',
  'permission.asked', 'permission.replied', 'permission.updated', 'permission.v2.asked', 'permission.v2.replied',
  'question.asked', 'question.replied', 'question.rejected',
  'question.v2.asked', 'question.v2.replied', 'question.v2.rejected',
  'session.next.prompted', 'session.next.prompt.admitted',
  'session.next.step.started', 'session.next.step.failed', 'session.next.tool.called',
]);

// OpenCode 2 runs plugins in a shared service with no TMUX_PANE; the reporter
// then finds the pane from the event's session and directory.
function report(event) {
  if (!event || !types.has(event.type)) return;
  const child = spawn(reporter, ['opencode'], { stdio: ['pipe', 'ignore', 'ignore'] });
  const timer = setTimeout(() => child.kill(), 3000);
  const done = once(child, 'close').catch(() => {}).finally(() => clearTimeout(timer));
  child.stdin.on('error', () => {});
  child.stdin.end(JSON.stringify(event));
  return done;
}

// Hooks are observational only. They do not change a permission decision,
// tool arguments, or prompt text. `event` supplies terminal states; the other
// hooks provide progress when an OpenCode release omits an event.
const plugin = async ({ directory }) => ({
  event: async ({ event }) => report(event),
  'chat.message': async ({ sessionID }) => {
    if (sessionID) report({
      type: 'session.next.prompted',
      properties: { sessionID },
      location: { directory },
    });
  },
  'tool.execute.before': async ({ sessionID, tool }) => {
    if (sessionID) report({
      type: 'session.next.tool.called',
      properties: { sessionID, tool },
      location: { directory },
    });
  },
  'permission.ask': async (permission) => {
    if (!permission || !permission.sessionID || !permission.id) return;
    report({
      type: 'permission.v2.asked',
      properties: {
        id: permission.id,
        sessionID: permission.sessionID,
        action: permission.action || permission.permission || '',
        resources: Array.isArray(permission.resources) ? permission.resources : permission.patterns || [],
        metadata: permission.metadata && typeof permission.metadata === 'object' ? permission.metadata : {},
      },
      location: { directory },
    });
  },
});

// Use execution boundaries rather than duplicate idle/status notifications:
// an idle notification after a failure would erase the interrupted state.
const v2Types = new Map([
  ['session.created', 'session.created'],
  ['session.renamed', 'session.updated'],
  ['session.deleted', 'session.deleted'],
  ['session.execution.started', 'session.next.prompted'],
  ['session.execution.succeeded', 'session.idle'],
  ['session.execution.failed', 'session.error'],
  ['session.execution.interrupted', 'session.error'],
  ['session.step.started', 'session.next.step.started'],
  ['session.tool.input.started', 'session.next.tool.called'],
  ['permission.asked', 'permission.asked'],
  ['permission.replied', 'permission.replied'],
  ['form.created', 'question.asked'],
  ['form.replied', 'question.replied'],
  ['form.cancelled', 'question.rejected'],
]);

async function observe(ctx, signal) {
  const events = ctx.event.subscribe({ signal, types: [...v2Types.keys()] });
  for await (const event of events) {
    if (signal.aborted) return;
    const type = v2Types.get(event.type);
    const data = event.data;
    const location = event.location ?? data?.location;
    if (!type || !data || (location && location.directory !== ctx.location.directory)) continue;
    let properties = { sessionID: data.sessionID };
    if (type === 'session.created' || type === 'session.updated') {
      properties.info = { id: data.sessionID, parentID: data.parentID, title: data.title };
    } else if (type === 'session.next.tool.called') {
      properties.tool = data.name;
    } else if (type === 'session.error') {
      properties.error = data.error ?? { message: data.reason };
    } else if (type === 'question.asked') {
      const { sessionID, id, title } = data.form;
      properties = { sessionID, id, metadata: { description: title } };
    } else if (type === 'permission.asked') {
      properties = data;
    } else if (type.endsWith('.replied') || type === 'question.rejected') {
      properties.requestID = data.requestID ?? data.id;
    }
    // Finish each write before a later event can change the same pane.
    await report({ type, properties, location });
  }
}

export default {
  id: 'canopy-agent-state',
  server: plugin, // OpenCode 1.18.29+
  setup(ctx) {
    const controller = new AbortController();
    observe(ctx, controller.signal).catch(error => {
      if (!controller.signal.aborted) console.warn('Canopy event stream failed', error);
    });
    return () => controller.abort();
  },
};
