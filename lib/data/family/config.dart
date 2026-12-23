/// Where family sharing keeps its locked records. These are not secrets: the
/// access rules in firebase/firestore.rules and the encryption protect them.
class ServiceConfig {
  const ServiceConfig({
    required this.project,
    required this.apiKey,
    this.firestore = 'https://firestore.googleapis.com',
    this.identity = 'https://identitytoolkit.googleapis.com',
    this.token = 'https://securetoken.googleapis.com',
  });
  final String project, apiKey, firestore, identity, token;

  /// False until the Firebase project's details are filled in below.
  bool get ready => project.isNotEmpty && apiKey.isNotEmpty;
}

const serviceConfig = ServiceConfig(
  project: String.fromEnvironment('FIREBASE_PROJECT'),
  apiKey: String.fromEnvironment('FIREBASE_KEY'),
);
