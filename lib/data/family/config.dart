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

  /// False without a Firebase project, which switches sharing off.
  bool get ready => project.isNotEmpty && apiKey.isNotEmpty;
}

const serviceConfig = ServiceConfig(
  project: 'budget-tracaker-495ca',
  apiKey: 'AIzaSyBKjL-ecOfk2f0zcyAH96ZQSx2W-MjZ79A',
);
