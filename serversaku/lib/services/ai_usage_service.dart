import '../data/ai_ops_models.dart';
import '../data/store.dart';

/// Tarif perkiraan per 1 juta token (USD). Harga model berubah cepat, jadi
/// angka ini dipakai hanya untuk estimasi dan mudah diganti di satu tempat.
class AiModelPrice {
  final double inputPerMillion;
  final double outputPerMillion;

  const AiModelPrice(this.inputPerMillion, this.outputPerMillion);
}

abstract final class AiUsageService {
  static const _prices = <String, AiModelPrice>{
    'opus': AiModelPrice(15, 75),
    'sonnet': AiModelPrice(3, 15),
    'haiku': AiModelPrice(0.8, 4),
    'gpt-5-mini': AiModelPrice(0.25, 2),
    'gpt-5': AiModelPrice(1.25, 10),
    'gpt-4o-mini': AiModelPrice(0.15, 0.6),
    'gpt-4o': AiModelPrice(2.5, 10),
    'gpt-4.1': AiModelPrice(2, 8),
    'gemini-3.5-flash-lite': AiModelPrice(0.1, 0.4),
    'gemini-2.5-pro': AiModelPrice(1.25, 10),
    'gemini-3': AiModelPrice(1.25, 10),
    'gemini': AiModelPrice(0.15, 0.6),
    'deepseek': AiModelPrice(0.27, 1.1),
    'grok': AiModelPrice(3, 15),
    'llama': AiModelPrice(0.2, 0.6),
    'mistral': AiModelPrice(0.2, 0.6),
  };

  static AiModelPrice priceFor(String model) {
    final lower = model.toLowerCase();
    for (final entry in _prices.entries) {
      if (lower.contains(entry.key)) return entry.value;
    }
    return const AiModelPrice(0, 0);
  }

  static double estimateCost(
    String model, {
    required int inputTokens,
    required int outputTokens,
  }) {
    final price = priceFor(model);
    return (inputTokens / 1000000) * price.inputPerMillion +
        (outputTokens / 1000000) * price.outputPerMillion;
  }

  /// Catat satu balasan agen. Mengembalikan record yang tersimpan.
  static Future<AiUsageRecord> record({
    required AppStore store,
    required String agent,
    required String model,
    required String inputText,
    required String outputText,
    String? sessionId,
    DateTime? time,
  }) async {
    final now = time ?? DateTime.now();
    final inputTokens = estimateTokens(inputText);
    final outputTokens = estimateTokens(outputText);
    final record = AiUsageRecord(
      id: '${now.microsecondsSinceEpoch}-${agent.hashCode & 0xffff}',
      time: now,
      agent: agent,
      model: model,
      inputTokens: inputTokens,
      outputTokens: outputTokens,
      costUsd: estimateCost(
        model,
        inputTokens: inputTokens,
        outputTokens: outputTokens,
      ),
      sessionId: sessionId,
    );
    final existing = await store.loadAiUsage();
    await store.saveAiUsage([record, ...existing]);
    return record;
  }

  static AiUsageSummary summarize(
    Iterable<AiUsageRecord> records, {
    DateTime? since,
    String? agent,
  }) {
    var summary = const AiUsageSummary();
    for (final record in records) {
      if (since != null && record.time.isBefore(since)) continue;
      if (agent != null && record.agent != agent) continue;
      summary = summary.add(record);
    }
    return summary;
  }

  static Map<String, AiUsageSummary> byModel(
    Iterable<AiUsageRecord> records, {
    DateTime? since,
  }) {
    final result = <String, AiUsageSummary>{};
    for (final record in records) {
      if (since != null && record.time.isBefore(since)) continue;
      final key = record.model.isEmpty ? 'unknown' : record.model;
      result[key] = (result[key] ?? const AiUsageSummary()).add(record);
    }
    return result;
  }

  static Map<String, AiUsageSummary> byAgent(
    Iterable<AiUsageRecord> records, {
    DateTime? since,
  }) {
    final result = <String, AiUsageSummary>{};
    for (final record in records) {
      if (since != null && record.time.isBefore(since)) continue;
      result[record.agent] =
          (result[record.agent] ?? const AiUsageSummary()).add(record);
    }
    return result;
  }

  /// Ringkasan per hari untuk [days] hari terakhir (termasuk hari ini).
  static List<({DateTime day, AiUsageSummary summary})> daily(
    Iterable<AiUsageRecord> records, {
    int days = 7,
    DateTime? now,
  }) {
    final today = now ?? DateTime.now();
    final start = DateTime(today.year, today.month, today.day);
    final buckets = <DateTime, AiUsageSummary>{};
    for (var i = days - 1; i >= 0; i--) {
      buckets[start.subtract(Duration(days: i))] = const AiUsageSummary();
    }
    for (final record in records) {
      final day = DateTime(
        record.time.year,
        record.time.month,
        record.time.day,
      );
      final current = buckets[day];
      if (current != null) buckets[day] = current.add(record);
    }
    return buckets.entries
        .map((e) => (day: e.key, summary: e.value))
        .toList();
  }

  static String formatTokens(int tokens) {
    if (tokens >= 1000000) {
      return '${(tokens / 1000000).toStringAsFixed(2)}M';
    }
    if (tokens >= 1000) {
      return '${(tokens / 1000).toStringAsFixed(1)}K';
    }
    return '$tokens';
  }

  static String formatCost(double usd) {
    if (usd <= 0) return '\$0.00';
    if (usd < 0.01) return '\$${usd.toStringAsFixed(4)}';
    return '\$${usd.toStringAsFixed(2)}';
  }
}
