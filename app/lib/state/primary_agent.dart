// Qwen Code is the app's primary agent. DSH stays available as the fallback
// engine and every other external agent remains secondary; this file is the
// single place that names the primary agent and orders it first.

const primaryAgentId = 'acp:qwen';
const primaryAgentLabel = 'Qwen Code';

bool isPrimaryAgentId(String? id) => id == primaryAgentId;

/// [items] with the primary agent first, every other item keeping its order.
List<T> primaryAgentFirst<T>(Iterable<T> items, String? Function(T) idOf) {
  final primary = <T>[];
  final rest = <T>[];
  for (final item in items) {
    (isPrimaryAgentId(idOf(item)) ? primary : rest).add(item);
  }
  return [...primary, ...rest];
}
