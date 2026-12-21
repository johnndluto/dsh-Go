// Phase 1: Qwen Code is the primary agent, but an explicit startup or
// last-used choice still wins and DSH stays the fallback.

import 'dart:convert';

import 'package:dsh_app/state/agent_backend_state.dart';
import 'package:dsh_app/state/agent_backend_state.dart' as agent_backend_state
    show dshStartupAgentId, resolveInitialChoice;
import 'package:dsh_app/state/agent_known_state.dart';
import 'package:dsh_app/state/hosts_state.dart';
import 'package:dsh_app/state/primary_agent.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('primary agent identity', () {
    test('names Qwen Code and keeps every other item in order', () {
      expect(primaryAgentId, 'acp:qwen');
      expect(isPrimaryAgentId(primaryAgentId), isTrue);
      expect(isPrimaryAgentId('claude'), isFalse);
      expect(primaryAgentFirst(['claude', 'acp:qwen', 'codex'], (id) => id), [
        'acp:qwen',
        'claude',
        'codex',
      ]);
    });
  });

  group('AgentBackendChoiceController initial engine', () {
    test('explicit startup and last-used preferences resolve normally', () {
      expect(agent_backend_state.resolveInitialChoice(startup: 'dsh', lastUsed: 'codex'), isNull);
      expect(agent_backend_state.resolveInitialChoice(startup: 'claude', lastUsed: 'codex'), 'claude');
      expect(agent_backend_state.resolveInitialChoice(startup: null, lastUsed: 'codex'), 'codex');
    });

    test('Qwen is chosen only when the host is untouched and Qwen is installed', () {
      expect(
        AgentBackendChoiceController._initialEngine(startup: null, lastUsed: null, primaryInstalled: true),
        primaryAgentId,
      );
      expect(
        AgentBackendChoiceController._initialEngine(startup: null, lastUsed: null, primaryInstalled: false),
        isNull,
      );
    });

    test('explicit startup and last-used choices win over the primary agent', () {
      expect(
        AgentBackendChoiceController._initialEngine(
          startup: agent_backend_state.dshStartupAgentId,
          lastUsed: null,
          primaryInstalled: true,
        ),
        isNull,
      );
      expect(
        AgentBackendChoiceController._initialEngine(startup: 'claude', lastUsed: 'codex', primaryInstalled: true),
        'claude',
      );
      expect(
        AgentBackendChoiceController._initialEngine(startup: null, lastUsed: 'codex', primaryInstalled: true),
        'codex',
      );
    });
  });

  group('primaryAgentKnown', () {
    test('reads the detection cache for the active host', () async {
      const host = HostRef.ssh('primary-known');
      SharedPreferences.setMockInitialValues({
        knownAgentsPrefsKey(host): jsonEncode([
          {'id': 'claude', 'label': 'Claude Code'},
          {'id': 'acp:qwen', 'label': 'Qwen Code'},
        ]),
      });
      final prefs = await SharedPreferences.getInstance();
      expect(primaryAgentKnown(prefs, host), isTrue);
      expect(primaryAgentKnown(prefs, const HostRef.ssh('other')), isFalse);
    });

    test('malformed or missing detection never adopts the primary', () async {
      const host = HostRef.ssh('primary-malformed');
      SharedPreferences.setMockInitialValues({knownAgentsPrefsKey(host): 'not json'});
      final prefs = await SharedPreferences.getInstance();
      expect(primaryAgentKnown(prefs, host), isFalse);
    });
  });
}
