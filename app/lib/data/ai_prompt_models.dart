/// Template prompt milik pengguna, disimpan di perangkat.
class AiPromptTemplate {
  final String id;
  final String name;
  final String body;

  const AiPromptTemplate({
    required this.id,
    required this.name,
    required this.body,
  });

  AiPromptTemplate copyWith({String? name, String? body}) =>
      AiPromptTemplate(
        id: id,
        name: name ?? this.name,
        body: body ?? this.body,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'body': body,
      };

  factory AiPromptTemplate.fromJson(Map<String, dynamic> json) =>
      AiPromptTemplate(
        id: json['id'] as String? ??
            '${DateTime.now().millisecondsSinceEpoch}',
        name: (json['name'] as String? ?? 'Prompt').trim(),
        body: json['body'] as String? ?? '',
      );
}
