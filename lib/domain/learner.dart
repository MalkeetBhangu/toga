class Learner {
  const Learner({required this.id, required this.name});

  final String id;
  final String name;

  Learner copyWith({String? id, String? name}) {
    return Learner(id: id ?? this.id, name: name ?? this.name);
  }
}
