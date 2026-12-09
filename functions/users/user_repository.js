const { getFirestore } = require("firebase-admin/firestore");
const { getAuth } = require("firebase-admin/auth");
const { HttpsError } = require("firebase-functions/v2/https");
const { normalize } = require("../utils/text_utils");

firestore = getFirestore();
userCollection = "usuarios";

async function getUser(uid) {
  const userDoc = await getFirestore()
      .collection(userCollection)
      .doc(uid)
      .get();

  return userDoc;
}

async function getUsersByRole(role) {
  return await getFirestore()
      .collection(userCollection)
      .where('role', '==', role)
      .get();
}

async function getUsersMatching(text) {
  const users = await getFirestore()
      .collection(userCollection)
      .get();
  const search = normalize(text.trim());
  const fullName = (doc) => normalize(
      `${doc.data().firstName} ${doc.data().lastName}`);

  return users.docs
      .filter((doc) => fullName(doc).includes(search) ||
          normalize(doc.data().mail ?? "").includes(search))
      .sort((a, b) => fullName(a).localeCompare(fullName(b)));
}

async function getUserUidByMail(mail) {
  try {
    return (await getAuth().getUserByEmail(mail)).uid;
  } catch (error) {
    if (error.code === "auth/user-not-found") {
      return null;
    }

    throw error;
  }
}

async function createUser(email, password, user) {
  let userAuthRecord;

  try {
    userAuthRecord = await getAuth().createUser({
        email: email.trim(),
        password: password
    });

    const userFirestoreRecord = await getFirestore()
        .collection(userCollection)
        .doc(userAuthRecord.uid)
        .create({
          ...user,
          createdAt: Date.now(),
        });

    return {
        uid: userAuthRecord.uid,
        email: userAuthRecord.email
    };
  } catch (error) {
    console.error("User creation failed:", error);

    if (error.code === "auth/email-already-exists") {
      throw new HttpsError("already-exists", "Ya existe un usuario asociado a este correo.");
    }
    else if (userAuthRecord) {
      try {
        await getAuth().deleteUser(userAuthRecord.uid);
      } catch (rollbackError) {
        console.error("Failed to rollback:", rollbackError);
      }
    }

    throw new HttpsError("internal", "Ha ocurrido un error al crear el usuario.");
  }
}

async function updateUser(uid, credentials, user) {
  const previousEmail = credentials.email
      ? (await getAuth().getUser(uid)).email
      : null;

  if (Object.keys(credentials).length > 0) {
    await getAuth().updateUser(uid, credentials);
  }

  try {
    await getFirestore()
        .collection(userCollection)
        .doc(uid)
        .update({
          ...user,
          updatedAt: Date.now(),
        });
  } catch (error) {
    console.error("User update failed:", error);

    if (previousEmail) {
      try {
        await getAuth().updateUser(uid, { email: previousEmail });
      } catch (rollbackError) {
        console.error("Failed to rollback:", rollbackError);
      }
    }

    throw new HttpsError("internal", "Ha ocurrido un error al modificar el usuario.");
  }
}

async function deleteUser(uid) {
  await getAuth().deleteUser(uid);

  await getFirestore()
      .collection(userCollection)
      .doc(uid)
      .delete();

  return;
}

module.exports = {
  getUser,
  getUsersByRole,
  getUsersMatching,
  getUserUidByMail,
  createUser,
  updateUser,
  deleteUser
};
