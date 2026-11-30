import 'learner.dart';

class Lease {
  const Lease({required this.expiresAt});

  final DateTime expiresAt;

  bool allowsAt(DateTime now) => now.isBefore(expiresAt);

  Lease copyWith({DateTime? expiresAt}) =>
      Lease(expiresAt: expiresAt ?? this.expiresAt);
}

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

  Lease get lease => Lease(expiresAt: privateAccessUntil);

  bool allowsPrivateAccessAt(DateTime now) => lease.allowsAt(now);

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
