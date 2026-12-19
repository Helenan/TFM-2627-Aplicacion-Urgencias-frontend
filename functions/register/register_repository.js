const { getFirestore } = require("firebase-admin/firestore");
const { HttpsError } = require("firebase-functions/v2/https");
const userRepository = require("../users/user_repository");
const specialtyRepository = require("../specialty/specialty_repository");

registerCollection = "registros";

async function getRegister(uid) {
  const registerDoc = await getFirestore()
      .collection(registerCollection)
      .where('uid', '==', uid)
      .get();

  return registerDoc;
}

async function getOpenRegisters(role, uid) {
  let query = getFirestore()
      .collection(registerCollection)
      .where('isOpen', '==', true);

  if (uid) {
    query = query.where(role, '==', uid);
  }

  return await query.get();
}

async function getOpenRegisterByIdentityDocument(identityDocument) {
  return await getFirestore()
      .collection(registerCollection)
      .where('isOpen', '==', true)
      .where('patient.identityDocument', '==', identityDocument)
      .get();
}

function pickLeastBusy(userDocs, registerDocs, assignedField) {
  const loads = userDocs.map((user) => registerDocs
      .filter((register) => register.data()[assignedField] === user.id)
      .length);
  const min = Math.min(...loads);
  const candidates = userDocs.filter((_, index) => loads[index] === min);

  return candidates[Math.floor(Math.random() * candidates.length)];
}

// Doctors with the specialty or any of its subspecialties are accepted
async function pickDoctorForSpecialty(specialtyId, openRegisters, excludedUid) {
  const doctors = await userRepository.getUsersByRole("doctor");
  const acceptedSpecialtyIds =
      await specialtyRepository.getSpecialtyAndSubspecialtyIds(specialtyId);

  const availableDoctors = doctors.docs.filter((doc) =>
      doc.id !== excludedUid &&
      acceptedSpecialtyIds.has(doc.data().specialtyId));

  return pickLeastBusy(availableDoctors, openRegisters, "doctor");
}

async function pickNurse(openRegisters, excludedUid) {
  const nurses = await userRepository.getUsersByRole("nurse");
  const availableNurses = excludedUid
    ? nurses.docs.filter((doc) => doc.id !== excludedUid)
    : nurses.docs;

  return pickLeastBusy(availableNurses, openRegisters, "nurse");
}

async function getEditableOpenRegisters(role, uid) {
  return (await getOpenRegisters(role, uid)).docs.map((doc) => {
    const data = doc.data();

    return { ref: doc.ref, data: () => data };
  });
}

async function pickReplacement(role, register, openRegisters, excludedUid) {
  return role === "doctor"
      ? await pickDoctorForSpecialty(
          register.data().specialtyId, openRegisters, excludedUid)
      : await pickNurse(openRegisters, excludedUid);
}

async function updateRegister(registerRef, changes) {
  await registerRef.update({
    ...changes,
    updatedAt: Date.now()
  });
}

async function registerPatient(register) {
  try {
    const registerRef = getFirestore()
        .collection(registerCollection)
        .doc();

    const openRegisters = (await getOpenRegisters()).docs;

    const doctor = register.doctor ??
        (await pickDoctorForSpecialty(register.specialtyId, openRegisters))?.id;
    const nurse = register.nurse ??
        (await pickNurse(openRegisters, null))?.id;

    if (!doctor) {
      throw new HttpsError(
        "failed-precondition",
        "No hay ningún doctor disponible para esta especialidad.",
        "no-doctor"
      );
    }

    await registerRef.create({
      ...register,
      doctor: doctor,
      nurse: nurse ?? null,
      createdAt: Date.now()
    });

    return {
      uid: registerRef.id
    };
  } catch (error) {
    if (error instanceof HttpsError) throw error;

    console.error("Patient register failed:", error);

    throw new HttpsError("internal", "Ha ocurrido un error al registrar al paciente.");
  }
}

module.exports = {
  getRegister,
  getOpenRegisters,
  getOpenRegisterByIdentityDocument,
  pickDoctorForSpecialty,
  pickReplacement,
  getEditableOpenRegisters,
  updateRegister,
  registerPatient
};