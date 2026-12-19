import 'dart:convert';

import 'package:cloud_functions/cloud_functions.dart';

import '../features/register/data/patient_register.dart';
import '../features/users/data/user.dart';

class RegisterService {
  final FirebaseFunctions _functions = FirebaseFunctions.instance;

  Future<void> assignStaff(PatientRegister patientRegister, User user) async {
    try {
      final callable = _functions.httpsCallable('assignStaff');

      await callable.call({
        'register': patientRegister.toJson(),
        'user': user.toJson(),
      });
    } on FirebaseFunctionsException {
      rethrow;
    }
  }

  Future<List<PatientRegister>> getAssignedRegisters() async {
    try {
      final callable = _functions.httpsCallable('getAssignedRegisters');

      final result = await callable.call();

      // The plugin returns Map<Object?, Object?>, which fromJson can't read
      final registers = jsonDecode(jsonEncode(result.data)) as List<dynamic>;

      return registers
          .map(
            (register) =>
                PatientRegister.fromJson(register as Map<String, dynamic>),
          )
          .toList();
    } on FirebaseFunctionsException {
      rethrow;
    }
  }

  Future<void> updateRegister(PatientRegister patientRegister) async {
    try {
      final callable = _functions.httpsCallable('updateRegister');

      await callable.call({'register': patientRegister.toJson()});
    } on FirebaseFunctionsException {
      rethrow;
    }
  }

  Future<void> registerPatient(PatientRegister patientRegister) async {
    try {
      final callable = _functions.httpsCallable('registerPatient');

      await callable.call({'register': patientRegister.toJson()});
    } on FirebaseFunctionsException {
      rethrow;
    }
  }
}
