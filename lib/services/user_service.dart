import 'dart:convert';

import 'package:cloud_functions/cloud_functions.dart';

import '../features/register/data/specialty.dart';
import '../features/users/data/enums/user_role.dart';
import '../features/users/data/user.dart';

typedef StaffMember = ({User user, int openRegisters, bool hasNeededSpecialty});

class UserService {
  final FirebaseFunctions _functions = FirebaseFunctions.instance;

  Future<void> createUser(String email, String password, User user) async {
    try {
      final callable = _functions.httpsCallable('createUser');

      await callable.call({
        'email': email,
        'password': password,
        'user': user.toJson(),
      });
    } on FirebaseFunctionsException {
      rethrow;
    }
  }

  Future<({List<User> users, bool hasMore})> searchUsers(String text) async {
    try {
      final callable = _functions.httpsCallable('searchUsers');

      final result = await callable.call({'text': text});

      final data = jsonDecode(jsonEncode(result.data)) as Map<String, dynamic>;

      return (
        users: (data['users'] as List<dynamic>)
            .map((user) => User.fromJson(user as Map<String, dynamic>))
            .toList(),
        hasMore: data['hasMore'] as bool,
      );
    } on FirebaseFunctionsException {
      rethrow;
    }
  }

  Future<({List<StaffMember> staff, bool hasMore})> searchStaff(
    UserRole role,
    String text, {
    Specialty? specialty,
  }) async {
    try {
      final callable = _functions.httpsCallable('searchStaff');

      final result = await callable.call({
        'role': role.name,
        'text': text,
        'specialty': specialty?.toJson(),
      });

      final data = jsonDecode(jsonEncode(result.data)) as Map<String, dynamic>;

      return (
        staff: (data['staff'] as List<dynamic>).map((item) {
          final member = item as Map<String, dynamic>;

          return (
            user: User.fromJson(member['user'] as Map<String, dynamic>),
            openRegisters: member['openRegisters'] as int,
            hasNeededSpecialty: member['hasNeededSpecialty'] as bool,
          );
        }).toList(),
        hasMore: data['hasMore'] as bool,
      );
    } on FirebaseFunctionsException {
      rethrow;
    }
  }

  Future<void> updateUser(User originalUser, User user, String password) async {
    try {
      final callable = _functions.httpsCallable('updateUser');

      await callable.call({
        'originalUser': originalUser.toJson(),
        'user': user.toJson(),
        'password': password,
      });
    } on FirebaseFunctionsException {
      rethrow;
    }
  }

  Future<void> deleteUser(User user) async {
    try {
      final callable = _functions.httpsCallable('deleteUser');

      await callable.call({'user': user.toJson()});
    } on FirebaseFunctionsException {
      rethrow;
    }
  }
}
