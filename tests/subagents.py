#!/usr/bin/env python3
"""Claude Code subagents reported as read-only children of their parent pane."""
import json
import os
from pathlib import Path
from support import install_agent_fixture
import subprocess as sp
import tempfile

ROOT = Path(__file__).resolve().parents[1]
socket = f'canopy-subagents-{os.getpid()}'
env = os.environ.copy()
env.pop('TMUX', None)
env.pop('TMUX_PANE', None)


def tm(*args):
    result = sp.run(['tmux', '-L', socket, *args], env=env, text=True,
                    capture_output=True, timeout=10)
    assert result.returncode == 0, (args, result.stderr)
    return result.stdout.strip()


try:
    with tempfile.TemporaryDirectory(prefix='canopy-subagents-', ignore_cleanup_errors=True) as directory:
        temp = Path(directory)
        state = temp / 'state'
        state.touch()
        install_agent_fixture(temp / 'claude')
        pane = tm('-f', '/dev/null', 'new-session', '-d', '-s', 'agents', '-x', '120', '-y', '30',
                  '-P', '-F', '#{pane_id}', str(temp / 'claude') + ' 600')
        tm('set-option', '-g', '@tmux-canopy-agents', 'on')
        other = tm('new-window', '-d', '-t', 'agents:', '-P', '-F', '#{pane_id}', 'sleep 600')
        tmux_env = tm('display-message', '-p', '-t', pane, '#{socket_path},#{pid},0')
        base = env | {'TMUX': tmux_env, 'TMUX_CANOPY_STATE': str(state)}

        def event(payload):
            result = sp.run([str(ROOT / 'scripts/agent-hook'), 'claude'], input=json.dumps(payload),
                            env=base | {'TMUX_PANE': pane}, text=True, capture_output=True, timeout=10)
            assert result.returncode == 0 and result.stdout == '', result.stderr

        def rows(*args):
            # Multi-line pane rows (and so subagent lines) need NUL framing.
            result = sp.run([str(ROOT / 'scripts/tree-source'), *args], env=base | {
                'TMUX_PANE': other, 'TMUX_CANOPY_NUL': '1'}, capture_output=True, text=True, timeout=10)
            assert result.returncode == 0, result.stderr
            return {record.split('\t', 1)[0]: record.split('\t', 1)[1]
                    for record in result.stdout.split('\0') if '\t' in record}

        def pane_row(*args):
            return rows(*args)['P:' + pane]

        def needs_input():
            result = sp.run([str(ROOT / 'scripts/tree-source'), '--needs-input'], env=base | {'TMUX_PANE': other},
                            capture_output=True, text=True, timeout=10)
            return result.stdout

        def option(name):
            return tm('display-message', '-p', '-t', pane, '#{@tmux_canopy_agent_' + name + '}')

        def preview():
            result = sp.run([str(ROOT / 'scripts/agent-preview'), 'P:' + pane], env=base | {'TMUX_PANE': other},
                            capture_output=True, text=True, timeout=10)
            return result.stdout

        session = {'session_id': 'main'}
        event(session | {'hook_event_name': 'SessionStart'})
        event(session | {'hook_event_name': 'UserPromptSubmit'})
        event(session | {'hook_event_name': 'SubagentStart', 'agent_id': 'a1', 'agent_type': 'Explore'})
        # A tool event can be the first sign of a subagent (hooks installed mid-run).
        event(session | {'hook_event_name': 'PostToolUse', 'agent_id': 'a2', 'agent_type': 'general-purpose',
                         'tool_name': 'Read'})
        for view in ((), ('--agents',)):
            lines = pane_row(*view).split('\n')
            assert any('Explore' in line and 'WORKING' in line for line in lines[1:]), (view, lines)
            assert any('general-purpose' in line and 'WORKING' in line for line in lines[1:]), (view, lines)
        assert option('status') == 'working'
        print('ok - subagents appear as child lines of their pane in Tree and Agents views')

        # Header renders carry the view's action footer; sidebar-source keeps
        # that record out of the list and stores it for fzf.
        import re
        plain = lambda text: re.sub(r'\x1b\[[0-9;]*m', '', text)
        header_env = {'TMUX_CANOPY_HEADER': '1'}

        def header_rows(*args):
            result = sp.run([str(ROOT / 'scripts/tree-source'), *args], env=base | header_env | {
                'TMUX_PANE': other, 'TMUX_CANOPY_NUL': '1'}, capture_output=True, text=True, timeout=10)
            assert result.returncode == 0, result.stderr
            return {record.split('\t', 1)[0]: record.split('\t', 1)[1]
                    for record in result.stdout.split('\0') if '\t' in record}

        assert plain(header_rows()['F:']) == '↵ focus  a actions  ^q close  ? help  / search', header_rows()
        assert plain(header_rows('--agents')['F:']) == 'F filters  ↵ focus  n waiting  > reply  i inspector'
        assert 'F:' not in rows(), 'only the sidebar render carries a footer'
        footer = Path(str(state) + '.footer')

        def sidebar_source():
            result = sp.run([str(ROOT / 'scripts/sidebar-source'), '--stable', '--read0'], env=base | {
                'TMUX_PANE': other, 'TMUX_CANOPY_RECORD_FORMAT': 'nul'}, capture_output=True, text=True, timeout=10)
            assert result.returncode == 0, result.stderr
            return result.stdout

        listed = sidebar_source()
        assert '\0F:\t' not in '\0' + listed and 'H:\t' in listed, listed[:200]
        assert plain(footer.read_text()) == '↵ focus  a actions  ^q close  ? help  / search\n', footer.read_text()
        tm('set-option', '-g', '@tmux-canopy-agents', 'off')
        sidebar_source()
        assert plain(footer.read_text()) == '↵ focus  a actions  ^q close  ? help  / search\n', footer.read_text()
        tm('set-option', '-g', '@tmux-canopy-agents', 'on')
        print('ok - Tree and Agents publish their action footer outside the selectable rows')

        # The default appearance (places, folders and icons) and pills draw the
        # same child lines; the plugin sets this option, so set it as it does.
        import re
        plain = lambda text: re.sub(r'\x1b\[[0-9;]*m', '', text)
        for appearance in ('places', 'pills'):
            tm('set-option', '-g', '@tmux_canopy_appearance', appearance)
            # Child status matches the parent row: places uses its quiet glyph.
            working = '▷' if appearance == 'places' else 'WORKING'
            for view in ((), ('--agents',)):
                lines = [plain(line) for line in pane_row(*view).split('\n')]
                assert any('Explore ' + working in line for line in lines[1:]), (appearance, view, lines)
                assert any('general-purpose ' + working in line for line in lines[1:]), (appearance, view, lines)
                if appearance == 'places':
                    assert not any('WORKING' in line for line in lines[1:]), lines
                if appearance == 'places':
                    # Each child branch starts in the pane's command column.
                    command = lines[0].index('claude')
                    branches = [re.search(r'[├╰]─', line).start() for line in lines[1:]]
                    assert branches == [command] * len(branches), (lines, command, branches)
            # Compact density has no room for child lines; the pane row counts them.
            tm('set-option', '-g', '@tmux-canopy-density', 'compact')
            lines = [plain(line) for line in pane_row().split('\n')]
            assert len(lines) == 1 and '+2' in lines[0], (appearance, lines)
            tm('set-option', '-gu', '@tmux-canopy-density')
        tm('set-option', '-gu', '@tmux_canopy_appearance')
        print('ok - places and pills appearances draw subagents under their pane, or count them when compact')

        # A subagent's permission request is attributed to it and marks the pane.
        event(session | {'hook_event_name': 'PermissionRequest', 'agent_id': 'a2', 'agent_type': 'general-purpose',
                         'tool_name': 'Bash', 'tool_input': {'command': 'make'}})
        lines = pane_row('--agents').split('\n')
        assert any('general-purpose' in line and 'NEEDS INPUT' in line for line in lines[1:]), lines
        assert any('Explore' in line and 'WORKING' in line for line in lines[1:]), lines
        tm('set-option', '-g', '@tmux_canopy_appearance', 'places')
        lines = [plain(line) for line in pane_row().split('\n')]
        assert any('general-purpose !' in line for line in lines[1:]), lines
        assert any('Explore ▷' in line for line in lines[1:]), lines
        # The pane's request comes first, then each subagent line with its age
        # at the edge.
        assert lines[1].strip(' │') == 'make', lines
        assert all(re.search(r'(<1m|[0-9]+[mh])$', line) for line in lines[2:]), lines
        tm('set-option', '-gu', '@tmux_canopy_appearance')
        requested = plain(preview())
        assert 'general-purpose' in requested and 'make' in requested
        assert f'P:{pane}\t' in needs_input()
        # Neither the main thread nor another subagent may clear it.
        event(session | {'hook_event_name': 'PostToolUse', 'tool_name': 'Bash'})
        event(session | {'hook_event_name': 'PostToolUse', 'agent_id': 'a1', 'agent_type': 'Explore',
                         'tool_name': 'Bash'})
        assert option('status') == 'needs-input' and option('request_agent') == 'a2'
        print('ok - a subagent request is attributed to that subagent and only it can clear the pane request')

        # Its own tool completion clears it; the pane goes back to working.
        event(session | {'hook_event_name': 'PostToolUse', 'agent_id': 'a2', 'agent_type': 'general-purpose',
                         'tool_name': 'Bash'})
        assert option('status') == 'working' and option('request_agent') == ''
        assert f'P:{pane}\t' not in needs_input()
        event(session | {'hook_event_name': 'SubagentStop', 'agent_id': 'a1', 'agent_type': 'Explore'})
        lines = pane_row().split('\n')
        assert not any('Explore' in line for line in lines[1:]), lines
        assert all(not entry.startswith('a1,') for entry in option('subagents').split(';'))
        assert option('status') == 'working'
        print('ok - subagent completion removes its row without changing the main thread status')

        # A subagent still waiting on input keeps the pane actionable even after
        # the main thread reports something else.
        event(session | {'hook_event_name': 'PermissionRequest', 'agent_id': 'a2', 'agent_type': 'general-purpose',
                         'tool_name': 'Edit'})
        event(session | {'hook_event_name': 'Stop'})
        assert option('status') == 'turn-ended'
        assert f'P:{pane}\t' in needs_input()
        session_token = 'S:' + tm('display-message', '-p', '-t', pane, '#{session_id}')
        state.write_text(session_token + '\n')
        assert '◆' in rows()[session_token], rows()[session_token]
        state.write_text('')
        print('ok - a waiting subagent rolls up as needs-input and is a jump target')

        event(session | {'hook_event_name': 'SubagentStop', 'agent_id': 'a2',
                         'agent_type': 'general-purpose'})
        assert option('status') == 'turn-ended' and option('request_agent') == ''
        assert option('subagents') == '' and f'P:{pane}\t' not in needs_input()
        event(session | {'hook_event_name': 'SubagentStart', 'agent_id': 'a4', 'agent_type': 'Plan'})
        event(session | {'hook_event_name': 'PermissionRequest', 'agent_id': 'a4',
                         'agent_type': 'Plan', 'tool_name': 'Bash'})
        event(session | {'hook_event_name': 'SubagentStop', 'agent_id': 'a4', 'agent_type': 'Plan'})
        assert option('status') == 'working' and option('request_agent') == ''
        assert option('subagents') == '' and f'P:{pane}\t' not in needs_input()
        print('ok - child completion clears outstanding requests and removes its row')

        # A background child disappears as soon as it stops, even if the
        # parent's next prompt has not yet arrived. If a SubagentStop was
        # missed, a parent Stop without running background tasks marks any
        # leftover working child done so it does not stay stuck in the tree.
        event(session | {'hook_event_name': 'SubagentStart', 'agent_id': 'a3', 'agent_type': 'Research'})
        event(session | {'hook_event_name': 'SubagentStop', 'agent_id': 'a3', 'agent_type': 'Research'})
        assert option('subagents') == ''
        event(session | {'hook_event_name': 'SubagentStart', 'agent_id': 'a3m', 'agent_type': 'MissedStop'})
        assert any('MissedStop' in line for line in pane_row().split('\n')[1:])
        event(session | {'hook_event_name': 'Stop'})
        assert 'a3m,MissedStop,done,' in option('subagents')
        assert not any('MissedStop' in line for line in pane_row().split('\n')[1:])
        event(session | {'hook_event_name': 'UserPromptSubmit'})
        assert option('subagents') == ''
        lines = pane_row().split('\n')
        assert not any('Research' in line or 'Explore' in line or 'MissedStop' in line for line in lines[1:]), lines
        print('ok - completed background children stay absent on the next prompt')

        # Legacy DONE entries are hidden and pruned on the next hook event.
        tm('set-option', '-p', '-t', pane, '@tmux_canopy_agent_subagents', 'old,Explore,done,1,')
        assert not any('Explore' in line for line in pane_row().split('\n')[1:])
        event(session | {'hook_event_name': 'UserPromptSubmit'})
        assert option('subagents') == ''
        event(session | {'hook_event_name': 'SubagentStart', 'agent_id': 'a2',
                         'agent_type': 'general-purpose'})
        assert any('general-purpose' in line for line in pane_row().split('\n')[1:])
        for index in range(12):
            event(session | {'hook_event_name': 'SubagentStart', 'agent_id': f'b{index}', 'agent_type': 'Plan'})
        assert len(option('subagents').split(';')) == 8
        event(session | {'hook_event_name': 'SessionEnd'})
        assert option('subagents') == ''
        print('ok - legacy rows are pruned, the list is capped, and session end clears it')

        # Delimiters and control bytes in agent_type cannot forge extra entries.
        event(session | {'hook_event_name': 'SessionStart'})
        event(session | {'hook_event_name': 'SubagentStart', 'agent_id': 'c1',
                         'agent_type': 'evil;x,done,1,\x1b[31m'})
        entries = option('subagents').split(';')
        assert len(entries) == 1 and entries[0].startswith('c1,') and '\x1b' not in entries[0], entries
        event(session | {'hook_event_name': 'SubagentStart', 'agent_id': '../bad id'})
        assert len(option('subagents').split(';')) == 1
        print('ok - subagent fields are sanitized and malformed ids are ignored')

        # Antigravity (agy) subagents spawned via invoke_subagent PostToolUse
        install_agent_fixture(temp / 'agy')
        agy_pane = tm('new-window', '-d', '-t', 'agents:', '-P', '-F', '#{pane_id}',
                      str(temp / 'agy') + ' 600')
        agy_base = base | {'TMUX_PANE': agy_pane}

        def agy_event(payload, event_name):
            result = sp.run([str(ROOT / 'scripts/agent-hook'), 'agy', event_name],
                            input=json.dumps(payload), env=agy_base, text=True,
                            capture_output=True, timeout=10)
            expected = '{"decision": ""}\n' if event_name == 'Stop' else '{}\n'
            assert result.returncode == 0 and result.stdout == expected, (result.stdout, result.stderr)

        agy_session = {'conversationId': 'agy-main'}
        agy_event(agy_session | {'invocationNum': 0, 'initialNumSteps': 0}, 'PreInvocation')
        agy_event(agy_session | {
            'stepIdx': 1,
            'toolCall': {
                'name': 'invoke_subagent',
                'args': {
                    'Subagents': [
                        {'Role': 'Codebase Researcher', 'TypeName': 'research'},
                        {'Role': 'Database Debugger', 'TypeName': 'debugger'}
                    ]
                }
            }
        }, 'PostToolUse')
        for view in ((), ('--agents',)):
            lines = rows(*view)['P:' + agy_pane].split('\n')
            assert any('Codebase Researcher' in line and 'WORKING' in line for line in lines[1:]), (view, lines)
            assert any('Database Debugger' in line and 'WORKING' in line for line in lines[1:]), (view, lines)
        print('ok - agy invoke_subagent renders subagent child rows in Tree and Agents views')

        # manage_subagents kill removes the targeted subagent row
        agy_event(agy_session | {
            'stepIdx': 2,
            'toolCall': {
                'name': 'manage_subagents',
                'args': {'Action': 'kill', 'ConversationIds': ['sub-1-1']}
            }
        }, 'PostToolUse')
        for view in ((), ('--agents',)):
            lines = rows(*view)['P:' + agy_pane].split('\n')
            assert not any('Codebase Researcher' in line for line in lines[1:]), (view, lines)
            assert any('Database Debugger' in line and 'WORKING' in line for line in lines[1:]), (view, lines)

        # manage_subagents kill_all removes all child rows
        agy_event(agy_session | {
            'stepIdx': 3,
            'toolCall': {
                'name': 'manage_subagents',
                'args': {'Action': 'kill_all'}
            }
        }, 'PostToolUse')
        for view in ((), ('--agents',)):
            lines = rows(*view)['P:' + agy_pane].split('\n')
            assert not any('Codebase Researcher' in line or 'Database Debugger' in line for line in lines[1:]), (view, lines)
        print('ok - agy manage_subagents removes killed child rows')

        # Re-invoke, then Stop with fullyIdle: True marks subagents done and hides child rows
        agy_event(agy_session | {
            'stepIdx': 4,
            'toolCall': {
                'name': 'invoke_subagent',
                'args': {'Subagents': [{'Role': 'Codebase Researcher', 'TypeName': 'research'}]}
            }
        }, 'PostToolUse')
        agy_event(agy_session | {'executionNum': 1, 'terminationReason': 'model_stop',
                                'error': '', 'fullyIdle': True}, 'Stop')
        for view in ((), ('--agents',)):
            lines = rows(*view)['P:' + agy_pane].split('\n')
            assert not any('Codebase Researcher' in line for line in lines[1:]), (view, lines)
        agy_subagents = tm('display-message', '-p', '-t', agy_pane, '#{@tmux_canopy_agent_subagents}')
        assert 'Codebase Researcher,done' in agy_subagents

        # Next prompt clears done subagents from options
        agy_event(agy_session | {'invocationNum': 1, 'initialNumSteps': 0}, 'PreInvocation')
        assert tm('display-message', '-p', '-t', agy_pane, '#{@tmux_canopy_agent_subagents}') == ''
        print('ok - agy fullyIdle Stop marks subagents done and next prompt prunes them')

finally:
    sp.run(['tmux', '-L', socket, 'kill-server'], env=env, capture_output=True)
