const userRepository = require('./user_repository');
const specialtyRepository = require('../specialty/specialty_repository');
const specialtyFunctions = require('../specialty/specialty_functions');
const registerFunctions = require('../register/register_functions');
const { onCall, HttpsError } = require("firebase-functions/v2/https");

const maxSearchResults = 50;

async function toUser(userData) {
  const { role, mail, firstName, lastName, specialityId } = userData;
  const user = { type: role, role, mail, firstName, lastName };

  if (role === "doctor") {
    user.speciality = await specialtyFunctions.resolveSpecialty(specialityId);
  }

  return user;
}

exports.resolveUser = async (uid) => {
  const userDoc = uid ? await userRepository.getUser(uid) : null;

  return userDoc?.exists ? await toUser(userDoc.data()) : null;
};

exports.searchUsers = onCall(async (request) => {
  console.log("Called 'searchUsers'")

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
      "No tienes permisos para consultar usuarios."
    );
  }

  const text = request.data?.text ?? "";

  if (typeof text !== "string") {
    throw new HttpsError("invalid-argument", "La búsqueda no es válida.");
  }

  const matches = await userRepository.getUsersMatching(text);

  return {
    users: await Promise.all(matches
        .slice(0, maxSearchResults)
        .map((doc) => toUser(doc.data()))),
    hasMore: matches.length > maxSearchResults
  };
});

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

  const mail = request.data?.user?.mail?.trim();

  if (typeof mail !== "string" || mail === "") {
    throw new HttpsError(
      "invalid-argument",
      "El usuario no es válido."
    );
  }

  const uid = await userRepository.getUserUidByMail(mail);

  if (!uid) {
    throw new HttpsError("not-found", "El usuario no existe.");
  }

  if (uid === request.auth.uid) {
    throw new HttpsError(
      "failed-precondition",
      "No puedes eliminar tu propia cuenta."
    );
  }

  const userDoc = await userRepository.getUser(uid);

  await registerFunctions.reassignOpenRegisters(uid, userDoc.data()?.role);
  await userRepository.deleteUser(uid);

  return { success: true };
});