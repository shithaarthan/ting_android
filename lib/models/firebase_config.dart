class FirebaseConfig {
  final String apiKey;
  final String appId;
  final String projectId;
  final String messagingSenderId;

  FirebaseConfig({
    required this.apiKey,
    required this.appId,
    required this.projectId,
    required this.messagingSenderId,
  });

  factory FirebaseConfig.fromJson(Map<String, dynamic> json) {
    return FirebaseConfig(
      apiKey: json['apiKey'] as String,
      appId: json['appId'] as String,
      projectId: json['projectId'] as String,
      messagingSenderId: json['messagingSenderId'] as String,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'apiKey': apiKey,
      'appId': appId,
      'projectId': projectId,
      'messagingSenderId': messagingSenderId,
    };
  }
}
