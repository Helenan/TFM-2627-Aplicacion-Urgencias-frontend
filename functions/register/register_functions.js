const userRepository = require('../users/user_repository');
const patientRepository = require('../patients/patient_repository');
const registerRepository = require('../register/register_repository');
const specialtyRepository = require('../specialty/specialty_repository');
const userFunctions = require('../users/user_functions');
const specialtyFunctions = require('../specialty/specialty_functions');
const { onCall, HttpsError } = require("firebase-functions/v2/https");

const editablePatientFields = {
  doctor: [
    "bloodGroup",
    "otherBloodGroup",
    "allergyKnowledge",
    "allergies",
    "actualMedication",
    "chronicDiseases",
    "otherMedicalInformation"
  ],
  nurse: [
    "bloodGroup",
    "otherBloodGroup",
    "allergyKnowledge",
    "allergies",
    "actualMedication",
    "chronicDiseases",
    "otherMedicalInformation"
  ]
};

async function reassignRegisters(uid, role, needsReassignment) {
  if (role !== "doctor" && role !== "nurse") {
    return;
  }

  const openRegisters = await registerRepository.getEditableOpenRegisters();
  const userRegisters =
      await registerRepository.getEditableOpenRegisters(role, uid);
  const reassignments = [];

  for (const register of userRegisters) {
    if (!(await needsReassignment(register))) {
      continue;
    }

    const newUser = await registerRepository.pickReplacement(
        role, register, openRegisters, uid);

    if (!newUser) {
      throw new HttpsError(
        "failed-precondition",
        "No hay ningún usuario que pueda hacerse cargo de sus registros abiertos."
      );
    }

    openRegisters.find((open) => open.ref.id === register.ref.id)
        .data()[role] = newUser.id;
    reassignments.push({ ref: register.ref, changes: { [role]: newUser.id } });
  }

  for (const { ref, changes } of reassignments) {
    await registerRepository.updateRegister(ref, changes);
  }
}

async function getAssignedOpenRegister(identityDocument, role, uid) {
  if (!identityDocument) {
    throw new HttpsError("failed-precondition", "Falta introducir el documento de identidad.");
  }

  const openRegisters =
      await registerRepository.getOpenRegisterByIdentityDocument(
          identityDocument);

  if (openRegisters.size !== 1) {
    console.error(`Found ${openRegisters.size} open registers for a patient`);

    throw new HttpsError(
      "failed-precondition",
      "No se ha podido identificar el registro."
    );
  }

  const registerDoc = openRegisters.docs[0];

  if (registerDoc.data()[role] !== uid) {
    throw new HttpsError(
      "permission-denied",
      "No estás asignado a este registro."
    );
  }

  return registerDoc;
}

exports.reassignAllOpenRegisters = (uid, role) =>
    reassignRegisters(uid, role, async () => true);

exports.reassignRegistersOutsideSpecialty = (uid, newSpecialtyId) =>
    reassignRegisters(uid, "doctor", async (register) => {
      const acceptedSpecialtyIds =
          await specialtyRepository.getSpecialtyAndSubspecialtyIds(
              register.data().specialtyId);

      return !acceptedSpecialtyIds.has(newSpecialtyId);
    });

exports.getAssignedRegisters = onCall(async (request) => {
    console.log("Called 'getAssignedRegisters'")

    if (!request.auth) {
      throw new HttpsError(
        "unauthenticated",
        "Debes iniciar sesión."
      );
    }

    const userDoc = await userRepository.getUser(request.auth.uid);
    const role = userDoc.data()?.role;

    if (role !== "doctor" && role !== "nurse") {
      throw new HttpsError(
        "permission-denied",
        "No tienes permisos para consultar registros."
      );
    }

    const assignedRegisters = (await registerRepository.getOpenRegisters()).docs
        .map((doc) => doc.data())
        .filter((register) => register[role] === request.auth.uid)
        .sort((a, b) => a.createdAt - b.createdAt);

    return await Promise.all(assignedRegisters.map(async (register) => {
        const { uid, ...patient } = register.patient;

        return {
          patient,
          symptoms: register.symptoms,
          specialty:
              await specialtyFunctions.resolveSpecialty(register.specialtyId),
          treatment: register.treatment,
          isOpen: register.isOpen,
          createdAt: register.createdAt
              ? new Date(register.createdAt).toISOString()
              : null,
          doctor: await userFunctions.resolveUser(register.doctor),
          nurse: await userFunctions.resolveUser(register.nurse)
        };
    }));
});

exports.updateRegister = onCall(async (request) => {
    console.log("Called 'updateRegister'")

    if (!request.auth) {
      throw new HttpsError(
        "unauthenticated",
        "Debes iniciar sesión."
      );
    }

    const userDoc = await userRepository.getUser(request.auth.uid);
    const role = userDoc.data()?.role;

    if (role !== "doctor" && role !== "nurse") {
      throw new HttpsError(
        "permission-denied",
        "No tienes permisos para modificar registros."
      );
    }

    const {register} = request.data ?? {};
    const registerDoc = await getAssignedOpenRegister(
        register?.patient?.identityDocument, role, request.auth.uid);
    const storedRegister = registerDoc.data();

    if (typeof register.symptoms !== "string" || register.symptoms.trim() === "") {
      throw new HttpsError("invalid-argument", "Los síntomas no son válidos.");
    }

    const patientChanges = Object.fromEntries(editablePatientFields[role]
        .filter((field) => register.patient[field] !== undefined)
        .map((field) => [field, register.patient[field]]));
    const changes = {
      patient: { ...storedRegister.patient, ...patientChanges },
      symptoms: register.symptoms
    };

    if (role === "doctor") {
      changes.treatment = register.treatment ?? null;
      changes.specialtyId = await specialtyRepository.getSpecialtyIdByName(
          register.specialty?.name);

      if (changes.specialtyId !== storedRegister.specialtyId) {
        const acceptedSpecialtyIds =
            await specialtyRepository.getSpecialtyAndSubspecialtyIds(
                changes.specialtyId);

        if (!acceptedSpecialtyIds.has(userDoc.data().specialtyId)) {
          const newDoctor = await registerRepository.pickDoctorForSpecialty(
              changes.specialtyId,
              (await registerRepository.getOpenRegisters()).docs);

          // The current doctor stays if nobody else is eligible
          if (newDoctor) {
            changes.doctor = newDoctor.id;
          }
        }
      }
    }

    await registerRepository.updateRegister(registerDoc.ref, changes);

    if (storedRegister.patient.uid) {
      await patientRepository.updatePatient(
          storedRegister.patient.uid, patientChanges);
    }

    return { success: true };
});

exports.assignStaff = onCall(async (request) => {
    console.log("Called 'assignStaff'")

    if (!request.auth) {
      throw new HttpsError(
        "unauthenticated",
        "Debes iniciar sesión."
      );
    }

    const userDoc = await userRepository.getUser(request.auth.uid);
    const role = userDoc.data()?.role;
    const {register, user} = request.data ?? {};
    const staffRole = user?.role;

    if (staffRole !== "doctor" && staffRole !== "nurse") {
      throw new HttpsError("invalid-argument", "El usuario no es válido.");
    }

    if (role !== "doctor" && !(role === "nurse" && staffRole === "nurse")) {
      throw new HttpsError(
        "permission-denied",
        "No tienes permisos para asignar personal."
      );
    }

    const registerDoc = await getAssignedOpenRegister(
        register?.patient?.identityDocument, role, request.auth.uid);

    await registerRepository.updateRegister(registerDoc.ref, {
      [staffRole]: await userFunctions.getStaffUid(user, staffRole)
    });

    return { success: true };
});

exports.registerPatient = onCall(async (request) => {
    console.log("Called 'registerPatient'")

    if (!request.auth) {
      throw new HttpsError(
        "unauthenticated",
        "Debes iniciar sesión."
      );
    }

    const userDoc = await userRepository.getUser(request.auth.uid);

    if (!userDoc.exists || userDoc.data().role !== "nurse") {
      throw new HttpsError(
        "permission-denied",
        "No tienes permisos para registrar pacientes."
      );
    }

    const {register} = request.data ?? {};
    const patient = register.patient;

    if (patient?.identityDocument == null) {
        throw new HttpsError("failed-precondition", "Falta introducir el documento de identidad.");
    }

    const patientOpenRegisters =
        await registerRepository.getOpenRegisterByIdentityDocument(
            patient.identityDocument);

    if (!patientOpenRegisters.empty) {
        throw new HttpsError("already-exists", "El paciente ya tiene un registro abierto.");
    }

    register.specialtyId =
        await specialtyRepository.getSpecialtyIdByName(register.specialty?.name);
    delete register.specialty;

    for (const staffRole of ["doctor", "nurse"]) {
      register[staffRole] = register[staffRole]
          ? await userFunctions.getStaffUid(register[staffRole], staffRole)
          : null;
    }

    if (patient?.uid == null) { // unknown patient
        const existingPatients = await patientRepository.getPatient(patient.identityDocument);

        let patientDocUid;

        if (existingPatients.empty) {
            patientDocUid = (await patientRepository.createPatient(patient)).uid;
        } else {
            patientDocUid = existingPatients.docs[0].id;
            await patientRepository.updatePatient(patientDocUid, patient);
        }

        register.patient.uid = patientDocUid;
    }

    return await registerRepository.registerPatient(register);
});
