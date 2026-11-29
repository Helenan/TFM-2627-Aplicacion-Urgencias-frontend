const userRepository = require('./user_repository');
const specialtyRepository = require('../specialty/specialty_repository');
const specialtyFunctions = require('../specialty/specialty_functions');
const { onCall, HttpsError } = require("firebase-functions/v2/https");

exports.resolveUser = async (uid) => {
  const userDoc = uid ? await userRepository.getUser(uid) : null;

  if (!userDoc?.exists) {
    return null;
  }

  const { role, mail, firstName, lastName, specialityId } = userDoc.data();
  const user = { type: role, role, mail, firstName, lastName };

  if (role === "doctor") {
    user.speciality = await specialtyFunctions.resolveSpecialty(specialityId);
  }

  return user;
};

exports.createUser = onCall(async (request) => {
  console.log("Called 'createUser'")

  if (!request.auth) {
    throw new HttpsError(
      "unauthenticated",
      "Debes iniciar sesión."
    );
  }

  const adminDoc = await userRepository.getUser(request.auth.uid);

  if (!adminDoc.exists || adminDoc.data().role !== "admin") {
    throw new HttpsError(
      "permission-denied",
      "No tienes permisos para crear usuarios."
    );
  }

  const { email, password, user } = request.data ?? {};

  const { speciality, ...userData } = user ?? {};

  if (userData.role === "doctor") {
    userData.specialityId =
        await specialtyRepository.getSpecialtyIdByName(speciality?.name);
  }

  return await userRepository.createUser(email, password, userData);
});

exports.deleteUser = onCall(async (request) => {
  console.log("Called 'deleteUser'")

  if (!request.auth) {
    throw new HttpsError(
      "unauthenticated",
      "Debes iniciar sesión."
    );
  }

  const adminDoc = await userRepository.getUser(request.auth.uid);

  if (!adminDoc.exists || adminDoc.data().role !== "admin") {
    throw new HttpsError(
      "permission-denied",
      "No tienes permisos para eliminar usuarios."
    );
  }

  const uid = request.data.uid;

  if (typeof uid !== "string" || uid.trim() === "") {
    throw new HttpsError(
      "invalid-argument",
      "El UID no es válido."
    );
  }

  if (uid === request.auth.uid) {
    throw new HttpsError(
      "failed-precondition",
      "No puedes eliminar tu propia cuenta."
    );
  }

  await userRepository.deleteUser(uid);

  return { success: true };
});