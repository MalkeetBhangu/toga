import 'learner.dart';

class Session {
  const Session({
    required this.learner,
    required this.privateAccessUntil,
    this.id = '',
    this.isOffline = false,
  });

  final Learner learner;
  final DateTime privateAccessUntil;
  final String id;
  final bool isOffline;

  bool allowsPrivateAccessAt(DateTime now) => now.isBefore(privateAccessUntil);

  Session copyWith({
    Learner? learner,
    DateTime? privateAccessUntil,
    String? id,
    bool? isOffline,
  }) {
    return Session(
      learner: learner ?? this.learner,
      privateAccessUntil: privateAccessUntil ?? this.privateAccessUntil,
      id: id ?? this.id,
      isOffline: isOffline ?? this.isOffline,
    );
  }
}
