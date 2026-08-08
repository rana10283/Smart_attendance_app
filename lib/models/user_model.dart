class UserModel {
  final String uid;
  final String name;
  final String email;
  final String role;
  final String regNo;

  UserModel({
    required this.uid,
    required this.name,
    required this.email,
    required this.role,
    this.regNo = '',
  });

  Map<String, dynamic> toMap() {
    return {
      'uid': uid,
      'name': name,
      'email': email,
      'role': role,
      'regNo': regNo,
    };
  }

  factory UserModel.fromMap(Map<dynamic, dynamic> map) {
    return UserModel(
      uid: map['uid'] ?? '',
      name: map['name'] ?? '',
      email: map['email'] ?? '',
      role: map['role'] ?? 'student',
      regNo: map['regNo'] ?? '',
    );
  }
}