// Phase 1: Qwen Code is the primary agent, but an explicit startup or
// last-used choice still wins and DSH stays the fallback.

import 'dart:convert';

import 'package:dsh_app/state/agent_backend_state.dart';
import 'package:dsh_app/state/agent_known_state.dart';
import 'package:dsh_app/state/hosts_state.dart';
import 'package:dsh_app/state/primary_agent.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FixedHost extends ActiveHostController {
  _FixedHost(this._host);
  final HostRef _host;

  @override
  HostRef build() => _host;
}

ProviderContainer _container(HostRef host) {
  final container = ProviderContainer(
    overrides: [activeHostProvider.overrideWith(() => _FixedHost(host))],
  );
  addTearDown(container.dispose);
  return container;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(AgentBackendChoiceController.resetPreload);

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

  group('primary agent launch choice', () {
    const host = HostRef.ssh('primary-launch');

    test('an untouched host enters Qwen once detection has seen it', () async {
      SharedPreferences.setMockInitialValues({
        knownAgentsPrefsKey(host): jsonEncode([
          {'id': 'claude', 'label': 'Claude Code'},
          {'id': 'acp:qwen', 'label': 'Qwen Code'},
        ]),
      });
      await AgentBackendChoiceController.preload(defaultHost: host);
      expect(_container(host).read(agentBackendChoiceProvider), primaryAgentId);
    });

    test('an untouched host stays on DSH when Qwen is not installed', () async {
      SharedPreferences.setMockInitialValues(<String, Object?>{});
      await AgentBackendChoiceController.preload(defaultHost: host);
      expect(_container(host).read(agentBackendChoiceProvider), isNull);
    });

    test('an explicit startup choice wins over the primary agent', () async {
      SharedPreferences.setMockInitialValues({
        StartupAgentController.keyFor(host): 'claude',
        knownAgentsPrefsKey(host): jsonEncode([
          {'id': 'acp:qwen', 'label': 'Qwen Code'},
        ]),
      });
      await AgentBackendChoiceController.preload(defaultHost: host);
      final container = _container(host);
      expect(container.read(agentBackendChoiceProvider), 'claude');
      expect(container.read(startupAgentProvider), 'claude');
    });

    test('a last-used choice wins over the primary agent', () async {
      SharedPreferences.setMockInitialValues({
        AgentBackendChoiceController.keyFor(host): 'codex',
        knownAgentsPrefsKey(host): jsonEncode([
          {'id': 'acp:qwen', 'label': 'Qwen Code'},
        ]),
      });
      await AgentBackendChoiceController.preload(defaultHost: host);
      expect(_container(host).read(agentBackendChoiceProvider), 'codex');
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

    test('malformed detection never adopts the primary', () async {
      const host = HostRef.ssh('primary-malformed');
      SharedPreferences.setMockInitialValues({knownAgentsPrefsKey(host): 'not json'});
      final prefs = await SharedPreferences.getInstance();
      expect(primaryAgentKnown(prefs, host), isFalse);
    });
  });
}
