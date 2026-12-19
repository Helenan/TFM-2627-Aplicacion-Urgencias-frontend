const specialtyRepository = require('../specialty/specialty_repository');
const { onCall, HttpsError } = require("firebase-functions/v2/https");
const { maxSearchResults } = require('../utils/search_utils');

exports.resolveSpecialty = async (uid) => {
    const specialtyDoc = uid
        ? await specialtyRepository.getSpecialty(uid)
        : null;

    return { name: specialtyDoc?.data()?.name ?? "Especialidad desconocida" };
};

exports.querySpecialty = onCall(async (request) => {
    console.log("Called 'querySpecialty'")

    if (!request.auth) {
      throw new HttpsError(
        "unauthenticated",
        "Debes iniciar sesión."
      );
    }

    const {name = ""} = request.data ?? {};

    if (typeof name !== "string") {
      throw new HttpsError("invalid-argument", "La búsqueda no es válida.");
    }

    const specialties =
        await specialtyRepository.getSpecialtiesStartingWith(name);

    return {
      specialties: specialties.slice(0, maxSearchResults),
      hasMore: specialties.length > maxSearchResults
    };
});
