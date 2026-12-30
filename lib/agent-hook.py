#!/usr/bin/env python3
"""Opt-in, observational lifecycle bridge for supported agent harnesses."""
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import time
sys.path.insert(0, str(Path(__file__).resolve().parent))
from subagent_state import (agent_id, format_subagents, list_field, next_entries, parse_subagents,
                            resolve_cursor_stop_id, update_subagent, with_cursor_subagent_fields)
import agent_reporting as core


def background_running(tasks):
    """Stop ends the turn, not the work: a run_in_background shell or subagent
    still listed as running keeps the agent working until a later Stop."""
    return isinstance(tasks, list) and any(
        isinstance(task, dict) and task.get('status', 'running') in ('running', 'pending')
        for task in tasks)


def normalized(kind, event, event_name=None):
    if kind in ('agy', 'antigravity'):
        kind = 'agy'
    # Copilot's payload has no event name, so its hook passes the name instead.
    name = (event_name if kind in ('agy', 'copilot') else
            event.get('hook_event_name') if kind in ('claude', 'gemini', 'cursor-agent', 'grok') else event.get('type'))
    if not isinstance(name, str):
        return None
    if kind == 'agy':
        if name == 'PreInvocation' and 'invocationNum' in event:
            return 'working', name
        if name == 'PostInvocation' and 'invocationNum' in event:
            return 'working', name
        if name == 'PostToolUse' and ('stepIdx' in event or isinstance(event.get('toolCall'), dict)):
            return 'working', name
        if name == 'Stop':
            if event.get('fullyIdle') is False:
                return 'working', name
            if event.get('error') or event.get('terminationReason') in ('error', 'max_steps_exceeded'):
                return 'interrupted', name
            if isinstance(event.get('fullyIdle'), bool) or 'executionNum' in event or 'terminationReason' in event:
                return 'turn-ended', name
            return None
        return None
    if kind == 'claude':
        mapping = {'SessionStart': 'ready', 'UserPromptSubmit': 'working',
                   'PermissionRequest': 'needs-input', 'Stop': 'turn-ended',
                   'StopFailure': 'interrupted', 'SessionEnd': 'session-ended',
                   'SubagentStart': 'subagent-start', 'SubagentStop': 'subagent-stop'}
        if name == 'Notification' and event.get('notification_type') == 'permission_prompt':
            return 'needs-input', name
        if name == 'PostToolUse':
            return 'clear-request', name
        if name == 'Stop' and background_running(event.get('background_tasks')):
            return 'working', name
    elif kind == 'gemini':
        mapping = {'SessionStart': 'ready', 'BeforeAgent': 'working',
                   'AfterAgent': 'turn-ended', 'SessionEnd': 'session-ended'}
        if name == 'Notification' and event.get('notification_type') == 'ToolPermission':
            return 'needs-input', name
        if name == 'AfterTool':
            return 'clear-request', name
    elif kind in ('pi', 'omp'):
        mapping = {'session_start': 'ready', 'agent_start': 'working',
                   'tool_execution_start': 'working',
                   'agent_end': 'turn-ended', 'agent_settled': 'turn-ended',
                   'agent_interrupted': 'interrupted', 'session_shutdown': 'session-ended'}
        if name == 'ui_prompt_start':
            return 'needs-input', name
        if name == 'ui_prompt_end':
            return 'clear-request', name
    elif kind == 'opencode':
        mapping = {'session.created': 'ready', 'session.updated': 'subagent-update', 'session.idle': 'turn-ended',
                    'session.error': 'interrupted', 'session.deleted': 'session-ended',
                    'permission.asked': 'needs-input', 'permission.updated': 'needs-input', 'permission.v2.asked': 'needs-input',
                   'question.asked': 'needs-input', 'question.v2.asked': 'needs-input',
                   'session.next.prompted': 'working', 'session.next.prompt.admitted': 'working',
                   'session.next.step.started': 'working', 'session.next.tool.called': 'working',
                   'session.next.step.failed': 'interrupted'}
        if name in ('permission.replied', 'permission.v2.replied',
                    'question.replied', 'question.v2.replied',
                    'question.rejected', 'question.v2.rejected'):
            return 'clear-request', name
        if name == 'session.status':
            status = opencode_payload(event).get('status') or {}
            state = status.get('type') if isinstance(status, dict) else status
            if state in ('busy', 'retry'):
                return 'working', name
            if state == 'idle':
                return 'turn-ended', name
    elif kind == 'copilot':
        mapping = {'sessionStart': 'ready', 'userPromptSubmitted': 'working',
                   'agentStop': 'turn-ended', 'sessionEnd': 'session-ended'}
        if name == 'notification' and event.get('notification_type') in ('permission_prompt', 'elicitation_dialog'):
            return 'needs-input', name
        if name in ('postToolUse', 'postToolUseFailure'):
            return 'clear-request', name
        if name == 'errorOccurred' and event.get('recoverable') is False:
            return 'interrupted', name
    elif kind == 'grok':
        # A subagent's own session reports with subagentType; its stops and
        # prompts are not the pane's.
        if event.get('subagentType'):
            return None
        mapping = {'SessionStart': 'ready', 'UserPromptSubmit': 'working',
                   'StopFailure': 'interrupted', 'StopCancelled': 'interrupted',
                   'SessionEnd': 'session-ended'}
        if name == 'Notification' and (event.get('notificationType') or event.get('notification_type')) == 'permission_prompt':
            return 'needs-input', name
        if name in ('PostToolUse', 'PostToolUseFailure'):
            return 'clear-request', name
        if name == 'Stop':
            # Grok also sends an observe-only Stop as the session closes.
            if event.get('reason', 'end_turn') != 'end_turn':
                return None
            return ('working' if background_running(event.get('backgroundTasks')) else 'turn-ended'), name
    elif kind == 'cursor-agent':
        mapping = {'sessionStart': 'ready', 'beforeSubmitPrompt': 'working',
                   'stop': 'turn-ended', 'sessionEnd': 'session-ended',
                   'subagentStart': 'subagent-start', 'subagentStop': 'subagent-stop'}
    else:
        return None
    state = mapping.get(name)
    return (state, name) if state else None


def opencode_payload(event):
    """V1 bus events use properties; some V2 encodings use data."""
    if not isinstance(event, dict):
        return {}
    for key in ('properties', 'data'):
        body = event.get(key)
        if isinstance(body, dict):
            return body
    return event


def opencode_directory(event):
    props = opencode_payload(event)
    info = props.get('info') if isinstance(props.get('info'), dict) else {}
    location = event.get('location') if isinstance(event.get('location'), dict) else {}
    directory = info.get('directory') or location.get('directory') or props.get('directory') or ''
    return directory if isinstance(directory, str) else ''


def opencode_info(event):
    info = opencode_payload(event).get('info')
    return info if isinstance(info, dict) else {}


def opencode_parent_session(event):
    return core.field(opencode_info(event).get('parentID'), 128)


def opencode_pane(session, event):
    """Resolve global OpenCode plugin events only to a uniquely verified pane."""
    directory = opencode_directory(event)
    bound, child, new_session = set(), set(), set()
    for candidate in core.agent_panes('opencode', ('source', 'session', 'pane_pid', 'process_pid',
                                                     'process_birth', 'subagents')):
        pane, root, path = candidate['pane'], candidate['root'], candidate['path']
        source, bound_session = candidate['source'], candidate['session']
        bound_pane_pid = candidate['pane_pid']
        bound_process, bound_birth, subagents = candidate['process_pid'], candidate['process_birth'], candidate['subagents']
        identity = candidate['identity']
        if source == 'opencode-hook' and bound_session == session and bound_pane_pid == root:
            if identity == (bound_process, bound_birth):
                bound.add(pane)
        elif source == 'opencode-hook' and any(entry[0] == session for entry in parse_subagents(subagents)):
            if identity == (bound_process, bound_birth):
                child.add(pane)
        elif (not bound_session or
              (source == 'opencode-hook' and bound_process and
                identity != (bound_process, bound_birth))) and directory:
            # Without a project directory there is no safe way to distinguish
            # this server event from another OpenCode session.
            if not core.same_directory(path, directory):
                continue
            new_session.add(pane)
    candidates = bound or child or new_session
    return next(iter(candidates)) if len(candidates) == 1 else ''


def session_id(kind, event):
    if kind == 'opencode':
        props = opencode_payload(event)
        info = props.get('info') if isinstance(props.get('info'), dict) else {}
        return core.field(props.get('sessionID') or info.get('id') or event.get('sessionID'), 128)
    if kind in ('pi', 'omp'):
        return core.field(event.get('session_id'), 128)
    if kind == 'agy':
        return core.field(event.get('conversationId'), 128)
    if kind == 'cursor-agent':
        return core.field(event.get('conversation_id') or event.get('session_id'), 128)
    if kind in ('copilot', 'grok'):
        return core.field(event.get('sessionId') or event.get('session_id'), 128)
    return core.field(event.get('session_id'), 128)


def subagent_id(kind, event, current=None):
    if kind == 'claude':
        return agent_id(event)
    if kind == 'cursor-agent':
        return resolve_cursor_stop_id(event, current['subagents'] if current else '')
    if kind == 'opencode' and current:
        session = session_id(kind, event)
        info = opencode_info(event)
        if session and info.get('parentID') == current['session']:
            return session
        if session and any(entry[0] == session for entry in parse_subagents(current['subagents'])):
            return session
    if kind == 'agy' and current:
        session = session_id(kind, event)
        if session and any(entry[0] == session for entry in parse_subagents(current['subagents'])):
            return session
    return ''


def find_agy_spawned_ids(event):
    """Find subagent conversationIds spawned at this step from Antigravity session metadata."""
    step_idx = event.get('stepIdx')
    transcript = event.get('transcriptPath')
    artifact_dir = event.get('artifactDirectoryPath')
    subagents_dir = None
    if isinstance(transcript, str) and transcript:
        p = Path(transcript).parent.parent / 'subagents'
        if p.is_dir():
            subagents_dir = p
    if not subagents_dir and isinstance(artifact_dir, str) and artifact_dir:
        p = Path(artifact_dir) / '.system_generated' / 'subagents'
        if p.is_dir():
            subagents_dir = p
    found = []
    if subagents_dir and step_idx is not None:
        try:
            for entry in os.scandir(subagents_dir):
                if entry.name.endswith('.json') and entry.is_file():
                    try:
                        with open(entry.path, 'r', encoding='utf-8') as f:
                            data = json.load(f)
                        if data.get('spawnStepIndex') == step_idx:
                            cid = data.get('conversationId')
                            if isinstance(cid, str) and re.fullmatch(r'[A-Za-z0-9_-]{1,64}', cid):
                                found.append(cid)
                    except (OSError, ValueError):
                        continue
        except OSError:
            pass
    return found


def with_opencode_subagent_fields(event):
    """Copy OpenCode child-session metadata into the shared subagent schema."""
    out = dict(event)
    info = opencode_info(event)
    label = list_field(info.get('agent'), 40)
    title = list_field(info.get('title'), 40)
    if label and title:
        label = list_field(f'{label}: {title}', 40)
    if label or title:
        out['agent_type'] = label or title
    props = opencode_payload(event)
    if not out.get('tool_name') and isinstance(props, dict):
        out['tool_name'] = (props.get('permission') or props.get('action') or props.get('tool') or
                            ('question' if event.get('type') in ('question.asked', 'question.v2.asked') else ''))
    return out


def event_tool(kind, event, name='', is_contract=False):
    if is_contract:
        return core.field(event.get('tool') or event.get('tool_name'), 80)
    if kind == 'opencode':
        if name != 'session.next.tool.called':
            return ''
        props = opencode_payload(event)
        return core.field(props.get('tool') or props.get('name') or event.get('tool_name'), 80)
    if kind == 'agy':
        call = event.get('toolCall')
        return core.field(call.get('name'), 80) if isinstance(call, dict) else ''
    return core.field(event.get('tool_name') or event.get('toolName'), 80)


def extract_question(detail, event=None):
    questions = detail.get('questions') if isinstance(detail, dict) else None
    if not isinstance(questions, list) and isinstance(event, dict):
        questions = event.get('questions')
    if isinstance(questions, list) and questions and isinstance(questions[0], dict):
        return questions[0].get('question') or questions[0].get('header') or ''
    if isinstance(detail, dict) and isinstance(detail.get('question'), str):
        return detail.get('question')
    if isinstance(event, dict) and isinstance(event.get('question'), str):
        return event.get('question')
    return ''


def event_error(kind, event):
    err = opencode_payload(event).get('error') if kind == 'opencode' else event.get('error')
    if isinstance(err, dict):
        data = err.get('data') if isinstance(err.get('data'), dict) else {}
        text = err.get('message') or data.get('message') or err.get('error') or ''
    elif isinstance(err, str):
        text = err
    else:
        text = ''
    if not text:
        if kind == 'agy' and event.get('terminationReason') == 'max_steps_exceeded':
            text = 'max steps exceeded'
        elif isinstance(event.get('message'), str):
            text = event.get('message')
        elif isinstance(event.get('reason'), str) and event.get('reason') not in (
                'user_interrupt', 'user_exit', 'cancelled', 'canceled', 'aborted', 'end_turn', 'shutdown'):
            text = event.get('reason')
    return core.field(text, 300)


def report(kind, event, event_name=None):
    if kind in ('agy', 'antigravity'):
        kind = 'agy'
    is_contract = kind == 'contract'
    if kind == 'contract':
        agent_kind = event.get('agent')
        if agent_kind == 'antigravity':
            agent_kind = 'agy'
        state = event.get('state')
        allowed = {'ready', 'working', 'needs-input', 'turn-ended', 'session-ended', 'interrupted'}
        if agent_kind not in ('claude', 'codex', 'opencode', 'gemini', 'pi', 'omp', 'agy', 'cursor-agent',
                              'copilot', 'grok', 'hermes') or state not in allowed:
            return
        request = event.get('request') if isinstance(event.get('request'), dict) else {}
        if state == 'needs-input' and not any(request.get(k) for k in ('id', 'summary', 'tool')):
            return
        event = {'session_id': event.get('session_id'), 'session_name': event.get('session_name'), 'state': state,
                 'tool_name': request.get('tool'), 'tool_input': {'description': request.get('summary', ''),
                 'command': request.get('command', '')}, 'error': event.get('error') or request.get('summary', ''),
                 'request': request, '_contract': True}
        kind = agent_kind
        result = (state, 'ContractReport')
    else:
        result = normalized(kind, event, event_name)
    session = session_id(kind, event)
    if not result or not session:
        return
    state, name = result
    if kind == 'opencode':
        # A child session is owned by its already-verified parent pane. Creation
        # supplies parentID; later child events resolve through stored child IDs.
        target = opencode_pane(opencode_parent_session(event) or session, event)
        if not target:
            return
        core.PANE = target
    meta = core.tmux('display-message', '-p', '-t', core.PANE,
                     '#{pane_id}|#{pane_pid}|#{pane_dead}|#{@tmux_canopy}|#{@tmux_canopy_slot}|#{@tmux_canopy_agent_alerts}|#{@tmux-canopy-inspector-exchange}')
    if meta.returncode:
        return
    pane, pid, dead, sidebar, slot, alerts, exchange = (meta.stdout.rstrip('\n').split('|') + [''] * 7)[:7]
    if pane != core.PANE or not pid.isdigit() or dead == '1' or sidebar == '1' or slot == '1':
        return
    identity = core.process_identity(pid, kind)
    if identity is None:
        return
    process_pid, process_birth = identity
    current = core.read_options(core.FIELDS + ('timer',))
    current_timer = current.pop('timer')
    if (current['source'] != kind + '-hook' or current['pane_pid'] != pid or
            current['process_pid'] != process_pid or current['process_birth'] != process_birth):
        current = {key: '' for key in core.FIELDS}
    # Claude can move a long conversation to a new session id when it compacts
    # it. The same verified process keeps its state under the new id; a compact
    # start never resets status mid-turn, and one from another process is ignored.
    if kind == 'claude' and name == 'SessionStart' and event.get('source') == 'compact':
        if current['session'] and current['session'] != session:
            if core.write(dict(current, session=session)):
                core.refresh()
        return
    # Events can be delayed across agent session resets. Once a session is
    # associated with a pane, only a fresh start may replace its identity. A
    # Claude prompt from the same verified process counts too (as in Codex):
    # it fires only for a prompt you submit, so a missed start cannot leave
    # the pane following a session that no longer reports. Other agents' turn
    # events can come from subagents' sessions, so they keep the strict rule.
    start = name in ('SessionStart', 'session_start', 'session.created', 'PreInvocation', 'sessionStart') or \
        (is_contract and state == 'ready') or (kind == 'claude' and name == 'UserPromptSubmit')
    agent = subagent_id(kind, event, current)
    child_event = kind in ('opencode', 'agy') and bool(agent)
    if kind == 'opencode' and name == 'session.updated' and not child_event:
        # Renaming a conversation must not renew its status or clear a request.
        title = core.field(opencode_info(event).get('title'), 80)
        if session == current['session'] and title and title != current['title']:
            if core.write(dict(current, title=title)):
                core.refresh()
        return
    # Grok can deliver a cancelled turn's report after the next prompt starts;
    # its promptId says which turn a report belongs to.
    prompt = core.field(event.get('promptId'), 128) if kind == 'grok' else ''
    if prompt and state in ('turn-ended', 'interrupted', 'working') and name != 'UserPromptSubmit' and \
            current['turn'] and current['turn'] != prompt:
        return
    if not child_event:
        if current['session'] and current['session'] != session and not start:
            return
        if current['session'] != session and start:
            current = {key: '' for key in core.FIELDS}
    now = str(int(time.time()))
    stored_session = current['session'] if child_event else session
    if kind == 'opencode' and agent:
        if name in ('session.created', 'session.updated'):
            state = 'subagent-update'
        elif name == 'session.deleted':
            state = 'subagent-stop'
        elif name in ('session.idle', 'session.error') or (name == 'session.status' and state == 'turn-ended'):
            state = 'subagent-done'
    elif kind == 'agy' and agent:
        if name == 'Stop' or state in ('turn-ended', 'interrupted'):
            state = 'subagent-done'
    if kind == 'cursor-agent':
        subagent_event = with_cursor_subagent_fields(event)
    elif kind == 'opencode':
        subagent_event = with_opencode_subagent_fields(event)
        if state == 'clear-request' and agent:
            entry = next((item for item in parse_subagents(current['subagents']) if item[0] == agent), None)
            if entry:
                subagent_event['tool_name'] = entry[4]
    else:
        subagent_event = event
    values = dict(current)
    if not child_event:
        title = core.field(event.get('session_name'), 80)
        if kind == 'opencode' and name == 'session.created':
            title = core.field(opencode_info(event).get('title'), 80)
        if title:
            values['title'] = title
    values.update(source=kind + '-hook', session=stored_session, pane_pid=pid,
                  process_pid=process_pid, process_birth=process_birth,
                  subagents=next_entries(current['subagents'], agent, subagent_event, state, now))
    if kind == 'agy' and name == 'PostToolUse':
        call = event.get('toolCall')
        if isinstance(call, dict) and call.get('name') == 'invoke_subagent':
            args = call.get('args') if isinstance(call.get('args'), dict) else {}
            specs = args.get('Subagents') if isinstance(args.get('Subagents'), list) else []
            if specs:
                entries = parse_subagents(values['subagents'])
                spawned = find_agy_spawned_ids(event)
                step = event.get('stepIdx', '0')
                for idx, spec in enumerate(specs):
                    if not isinstance(spec, dict):
                        continue
                    spec_id = spec.get('conversationId') or spec.get('subagent_id') or spec.get('agent_id')
                    sub_id = spec_id if (isinstance(spec_id, str) and re.fullmatch(r'[A-Za-z0-9_-]{1,64}', spec_id)) else (spawned[idx] if idx < len(spawned) else f"sub-{step}-{idx + 1}")
                    role = spec.get('Role') or spec.get('TypeName') or 'subagent'
                    update_subagent(entries, sub_id, {'agent_type': role}, 'working', now)
                values['subagents'] = format_subagents(entries)
        elif isinstance(call, dict) and call.get('name') in ('manage_subagents', 'manage_task'):
            args = call.get('args') if isinstance(call.get('args'), dict) else {}
            action = args.get('Action')
            if action == 'kill_all':
                values['subagents'] = ''
            elif action == 'kill':
                targets = set()
                cids = args.get('ConversationIds')
                if isinstance(cids, list):
                    targets.update(str(cid) for cid in cids if isinstance(cid, str))
                elif isinstance(cids, str):
                    targets.add(cids)
                cid = args.get('ConversationId')
                if isinstance(cid, str):
                    targets.add(cid)
                tid = args.get('TaskId')
                if isinstance(tid, str):
                    targets.add(tid)
                if targets:
                    entries = [entry for entry in parse_subagents(values['subagents']) if entry[0] not in targets]
                    values['subagents'] = format_subagents(entries)
    # Only a request's own agent (or the main thread) can clear it.
    if state == 'subagent-stop' and current['status'] == 'needs-input' and \
            current['request_agent'] == agent:
        state = 'working'
    elif state == 'clear-request' and current['status'] == 'needs-input' and \
            current['request_agent'] == agent and \
            (kind not in ('claude', 'gemini') or core.field(event.get('tool_name'), 80) == current['tool']):
        if kind == 'opencode':
            props = opencode_payload(event)
            reply_id = core.field(props.get('permissionID') or props.get('requestID') or props.get('id'), 128)
            if not reply_id or reply_id != current['request']:
                return
        state = 'working'
    elif (agent and state != 'needs-input') or state in ('clear-request', 'subagent-start', 'subagent-stop'):
        if state == 'clear-request' and not agent and current['status'] == 'working':
            tool = event_tool(kind, event, name, is_contract)
            if tool:
                values['tool'] = tool
        # Subagent progress leaves the main thread's status and its age alone.
        if values['subagents'] == current['subagents'] and values['tool'] == current['tool']:
            return
        values['updated'] = current['updated'] or now
        core.inspector_fields(current, values, event, exchange if kind == "claude" else "off", agent)
        if core.write(values):
            core.refresh()
        return
    values.update(status=state, updated=now, request_agent=agent if state == 'needs-input' else '')
    if kind == 'grok' and name == 'UserPromptSubmit':
        values['turn'] = prompt
    if state == 'needs-input' and kind != 'opencode' and current['status'] == 'needs-input' and \
            current['request_agent'] == agent and current['tool'] and not core.field(event.get('tool_name'), 80):
        # Claude follows PermissionRequest with a tool-less permission_prompt
        # Notification for the same request. Replacing the request would drop
        # the tool its PostToolUse must match to clear it.
        values['updated'] = current['updated'] or now
    elif state == 'needs-input':
        tool = core.field(event.get('tool_name'), 80)
        detail = event.get('tool_input') or event.get('details') or {}
        if not isinstance(detail, dict):
            detail = {}
        props = opencode_payload(event) if kind == 'opencode' else {}
        if kind == 'opencode':
            tool = core.field(props.get('permission') or props.get('action') or props.get('tool'), 80)
            metadata = props.get('metadata') if isinstance(props.get('metadata'), dict) else {}
            detail = metadata
            asked = extract_question(props, event)
            if asked and not detail.get('description'):
                detail = dict(detail, description=asked)
            if not tool and (asked or name in ('question.asked', 'question.v2.asked')):
                tool = 'question'
            if not event.get('message') and not detail.get('description') and tool:
                values['summary'] = core.field(
                    'Question requested' if tool in core.QUESTION_TOOLS else f"{tool} permission requested", 300)
            patterns = props.get('resources') if isinstance(props.get('resources'), list) else props.get('patterns')
            if not detail.get('command') and isinstance(patterns, list):
                detail = dict(detail, command=', '.join(core.field(item, 120) for item in patterns if isinstance(item, str)))
        else:
            asked = extract_question(detail, event)
            if asked and not detail.get('description'):
                detail = dict(detail, description=asked)
            if not tool and (asked or event.get('notification_type') == 'elicitation_dialog'):
                tool = 'question'
        values['tool'] = tool
        is_question = tool in core.QUESTION_TOOLS
        values['summary'] = (core.field(event.get('message'), 300) or
                             core.field(detail.get('description'), 300) or
                             (core.field(f"{tool} permission requested", 300) if kind == 'opencode' and tool and not is_question else
                              'Question requested' if is_question else
                              'Approval requested' if tool else 'Input requested'))
        if agent:
            values['summary'] = core.field(f"{list_field(event.get('agent_type'), 40) or 'Subagent'}: {values['summary']}", 300)
        values['command'] = core.field(detail.get('command'), 500)
        request_id = ''
        if is_contract:
            request_id = core.field((event.get('request') or {}).get('id'), 128) if isinstance(event.get('request'), dict) else ''
        elif kind == 'opencode':
            request_id = core.field(props.get('requestID') or props.get('permissionID') or props.get('id'), 128) if isinstance(props, dict) else ''
        values['request'] = request_id or hashlib.sha256(json.dumps([session, name, tool, detail],
                                                                     sort_keys=True, default=str).encode()).hexdigest()[:24]
    else:
        tool = event_tool(kind, event, name, is_contract) if (state == 'working' and not agent) else ''
        summary = event_error(kind, event) if (state == 'interrupted' and not agent) else ''
        values.update(tool=tool, summary=summary, command='', request='')
    core.inspector_fields(current, values, event, exchange if kind == "claude" else "off", agent)
    if core.write(values):
        core.schedule_expiry(process_pid, process_birth, current_timer)
        core.alert(alerts, current, values, kind, event.get('last_assistant_message'))
        core.refresh()


def main():
    kind = sys.argv[1] if len(sys.argv) > 1 else ''
    if kind == 'antigravity':
        kind = 'agy'
    event_arg = sys.argv[2] if kind in ('agy', 'copilot') and len(sys.argv) > 2 else ''
    # The adapter is observational. It never registers PreToolUse and never
    # returns a permission decision that could authorize a tool.
    response = '{"decision": ""}' if event_arg == 'Stop' else '{}'
    # Cursor Agent requires an explicit allow response for subagentStart (and
    # only that event); every other reply is the inert default below.
    # Cursor can treat a missing allow as a block, so stdin is read/parsed
    # (bounded, same as always) and this decision is made before any
    # TMUX/pane gating below, ensuring every exit path for a subagentStart
    # event - including missing TMUX or an invalid pane - prints allow.
    cursor_response = '{}'

    def emit():
        if kind == 'agy':
            print(response)
        elif kind == 'cursor-agent':
            print(cursor_response)

    try:
        raw = sys.stdin.buffer.read(131073)
        oversized = len(raw) > 131072
        # Oversized stdin cannot be parsed into an event, so cursor_response
        # never leaves its inert '{}' default for this request.
        event = {} if oversized else (json.loads(raw) if raw.strip() else {})
    except (OSError, ValueError):
        oversized, event = False, None
    if not isinstance(event, dict):
        emit()
        return
    if kind == 'cursor-agent' and event.get('hook_event_name') == 'subagentStart':
        cursor_response = '{"permission":"allow"}'
    if oversized or kind not in ('claude', 'opencode', 'gemini', 'pi', 'omp', 'agy', 'cursor-agent', 'copilot', 'grok', 'contract'):
        emit()
        return
    if not re.fullmatch(r'%[0-9]+', core.PANE):
        if kind == 'opencode':
            # OpenCode 2 runs plugins in a shared service outside tmux: route
            # by the event's session and directory, as report() does.
            core.PANE = opencode_pane(opencode_parent_session(event) or session_id(kind, event), event)
        else:
            # No pane in the environment, as in a Claude Code background
            # session: find it from the process tree, or the pane attached to
            # the session.
            target_kind = event.get('agent') if kind == 'contract' else kind
            if target_kind == 'antigravity':
                target_kind = 'agy'
            core.PANE = core.pane_from_ancestry(target_kind or '', core.field(event.get('session_id'), 128))
        if not core.PANE:
            emit()
            return
    # Exactly one emit() must run past this point, however report() exits:
    # a single try/except/finally, followed by one unconditional emit().
    try:
        lock_fd = core.pane_lock(core.PANE[1:])
    except (OSError, ValueError, KeyError, TypeError, AttributeError):
        lock_fd = None
    if not lock_fd:
        emit()
        return
    try:
        report(kind, event, event_arg)
    except (OSError, ValueError, KeyError, TypeError, AttributeError, subprocess.TimeoutExpired):
        pass
    finally:
        core.pane_unlock(lock_fd)
    emit()


if __name__ == '__main__':
    main()
