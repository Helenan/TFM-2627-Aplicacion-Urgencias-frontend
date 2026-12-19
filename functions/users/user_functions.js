const userRepository = require('./user_repository');
const specialtyRepository = require('../specialty/specialty_repository');
const specialtyFunctions = require('../specialty/specialty_functions');
const registerFunctions = require('../register/register_functions');
const registerRepository = require('../register/register_repository');
const { onCall, HttpsError } = require("firebase-functions/v2/https");
const { FieldValue } = require("firebase-admin/firestore");
const { maxSearchResults } = require('../utils/search_utils');

async function toUser(userData) {
  const { role, mail, firstName, lastName, specialtyId } = userData;
  const user = { type: role, role, mail, firstName, lastName };

  if (role === "doctor") {
    user.specialty = await specialtyFunctions.resolveSpecialty(specialtyId);
  }

  return user;
}

exports.resolveUser = async (uid) => {
  const userDoc = uid ? await userRepository.getUser(uid) : null;

  return userDoc?.exists ? await toUser(userDoc.data()) : null;
};

exports.getStaffUid = async (user, role) => {
  const mail = user?.mail?.trim();
  const uid = mail ? await userRepository.getUserUidByMail(mail) : null;
  const userDoc = uid ? await userRepository.getUser(uid) : null;

  if (userDoc?.data()?.role !== role) {
    throw new HttpsError("not-found", "El usuario no existe.");
  }

  return uid;
};

exports.searchStaff = onCall(async (request) => {
  console.log("Called 'searchStaff'")

  if (!request.auth) {
    throw new HttpsError(
      "unauthenticated",
      "Debes iniciar sesión."
    );
  }

  const userDoc = await userRepository.getUser(request.auth.uid);
  const userRole = userDoc.data()?.role;

  if (userRole !== "doctor" && userRole !== "nurse") {
    throw new HttpsError(
      "permission-denied",
      "No tienes permisos para consultar el personal."
    );
  }

  const { role, text = "", specialty } = request.data ?? {};

  if ((role !== "doctor" && role !== "nurse") || typeof text !== "string") {
    throw new HttpsError("invalid-argument", "La búsqueda no es válida.");
  }

  const matches = (await userRepository.getUsersMatching(text))
      .filter((doc) => doc.data().role === role);
  const openRegisters = (await registerRepository.getOpenRegisters()).docs;
  const neededSpecialtyIds = role === "doctor" && specialty?.name
      ? await specialtyRepository.getSpecialtyAndSubspecialtyIds(
          await specialtyRepository.getSpecialtyIdByName(specialty.name))
      : new Set();

  const staff = await Promise.all(matches.map(async (doc) => ({
    user: await toUser(doc.data()),
    openRegisters: openRegisters
        .filter((register) => register.data()[role] === doc.id)
        .length,
    hasNeededSpecialty: neededSpecialtyIds.has(doc.data().specialtyId)
  })));
  const specialtyName = (member) => member.user.specialty?.name ?? "";

  // Sorted by specialties first, then by specialty and workload
  staff.sort((a, b) =>
      b.hasNeededSpecialty - a.hasNeededSpecialty ||
      specialtyName(a).localeCompare(specialtyName(b)) ||
      a.openRegisters - b.openRegisters);

  return {
    staff: staff.slice(0, maxSearchResults),
    hasMore: staff.length > maxSearchResults
  };
});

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

  const { specialty, ...userData } = user ?? {};

  if (userData.role === "doctor") {
    userData.specialtyId =
        await specialtyRepository.getSpecialtyIdByName(specialty?.name);
  }

  return await userRepository.createUser(email, password, userData);
});

exports.updateUser = onCall(async (request) => {
  console.log("Called 'updateUser'")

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
      "No tienes permisos para modificar usuarios."
    );
  }

  const { originalUser, user, password } = request.data ?? {};
  const originalMail = originalUser?.mail?.trim();
  const mail = user?.mail?.trim();

  if (!originalMail || !mail) {
    throw new HttpsError("invalid-argument", "El usuario no es válido.");
  }

  const uid = await userRepository.getUserUidByMail(originalMail);
  const storedUser = uid ? (await userRepository.getUser(uid)).data() : null;

  if (!storedUser) {
    throw new HttpsError("not-found", "El usuario no existe.");
  }

  const { type, role, firstName, lastName, specialty } = user;

  if (uid === request.auth.uid && role !== storedUser.role) {
    throw new HttpsError(
      "failed-precondition",
      "No puedes cambiar tu propio rol."
    );
  }

  const credentials = {};

  if (mail.toLowerCase() !== originalMail.toLowerCase()) {
    if (await userRepository.getUserUidByMail(mail)) {
      throw new HttpsError(
        "already-exists",
        "Ya existe un usuario asociado a este correo."
      );
    }

    credentials.email = mail;
  }

  if (password) {
    credentials.password = password;
  }

  const specialtyId = role === "doctor"
      ? await specialtyRepository.getSpecialtyIdByName(specialty?.name)
      : null;

  if (role !== storedUser.role) {
    await registerFunctions.reassignAllOpenRegisters(uid, storedUser.role);
  } else if (role === "doctor" && specialtyId !== storedUser.specialtyId) {
    await registerFunctions.reassignRegistersOutsideSpecialty(uid, specialtyId);
  }

  await userRepository.updateUser(uid, credentials, {
    type,
    role,
    mail,
    firstName,
    lastName,
    specialtyId: specialtyId ?? FieldValue.delete()
  });

  return { success: true };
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

  await registerFunctions.reassignAllOpenRegisters(uid, userDoc.data()?.role);
  await userRepository.deleteUser(uid);

  return { success: true };
});