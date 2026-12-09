import 'dart:convert';

import 'package:cloud_functions/cloud_functions.dart';

import '../features/users/data/user.dart';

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
