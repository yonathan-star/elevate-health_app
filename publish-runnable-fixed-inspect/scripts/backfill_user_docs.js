
/**
 * Backfill users/{uid} documents in Firestore with email and initial fields
 * Usage:
 * 1) Create a Firebase service account JSON and set GOOGLE_APPLICATION_CREDENTIALS
 *    or place the file next to this script and set the path in the code.
 * 2) npm install firebase-admin
 * 3) node backfill_user_docs.js
 */

const admin = require('firebase-admin');

// If you have a service account JSON set via GOOGLE_APPLICATION_CREDENTIALS,
// admin.initializeApp() will pick it up automatically. Otherwise uncomment
// the lines below and set a path.
// const serviceAccount = require('./service-account.json');
// admin.initializeApp({ credential: admin.credential.cert(serviceAccount) });

admin.initializeApp();

const db = admin.firestore();

async function run() {
  console.log('Listing users from Firebase Auth...');
  const listAllUsers = async (nextPageToken) => {
    // List batch of users, 1000 at a time.
    const result = await admin.auth().listUsers(1000, nextPageToken);
    return result;
  };

  let pageToken;
  do {
    const result = await listAllUsers(pageToken);
    for (const user of result.users) {
      const uid = user.uid;
      const email = user.email || null;
      console.log(`Ensuring users/${uid} with email=${email}`);
      const ref = db.collection('users').doc(uid);
      await ref.set({
        email: email,
        friends: [],
        incoming_friend_requests: [],
        updated_at: admin.firestore.FieldValue.serverTimestamp(),
      }, { merge: true });
    }
    pageToken = result.pageToken;
  } while (pageToken);

  console.log('Backfill complete');
}

run().catch(err => {
  console.error('Backfill failed:', err);
  process.exit(1);
});
