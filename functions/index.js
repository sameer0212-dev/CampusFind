// Template Cloud Functions for CampusFind (NOT deployed automatically).
// Deploying scheduled Cloud Functions requires the Firebase Blaze plan and
// explicit project-owner approval.

const { onSchedule } = require("firebase-functions/v2/scheduler");
const admin = require("firebase-admin");

admin.initializeApp();
const db = admin.firestore();

const ARCHIVE_AFTER_DAYS = 90;

/**
 * Runs daily at 03:00 Asia/Karachi time and archives item reports older than
 * ARCHIVE_AFTER_DAYS that have NO unresolved claims and are not currently
 * marked as 'claimed' or already 'archived'.
 */
exports.archiveStaleItems = onSchedule(
  {
    schedule: "0 3 * * *",
    timeZone: "Asia/Karachi",
    region: "us-central1",
  },
  async () => {
    const cutoffDate = new Date(
      Date.now() - ARCHIVE_AFTER_DAYS * 24 * 60 * 60 * 1000
    );
    const cutoffTimestamp = admin.firestore.Timestamp.fromDate(cutoffDate);

    const [oldItemsSnap, pendingClaimsSnap] = await Promise.all([
      db.collection("items").where("createdAt", "<", cutoffTimestamp).get(),
      db.collection("claims").where("status", "==", "pending").get(),
    ]);

    if (oldItemsSnap.empty) {
      return;
    }

    const protectedItemIds = new Set();
    pendingClaimsSnap.forEach((doc) => {
      const itemId = doc.data().itemId;
      if (typeof itemId === "string" && itemId.trim().length > 0) {
        protectedItemIds.add(itemId.trim());
      }
    });

    const batchSize = 400;
    let batch = db.batch();
    let ops = 0;
    let archivedCount = 0;

    for (const doc of oldItemsSnap.docs) {
      const status = String(doc.data().status || "").trim();
      if (status === "archived" || status === "claimed") continue;
      if (protectedItemIds.has(doc.id)) continue;

      batch.update(doc.ref, {
        status: "archived",
        archivedAt: admin.firestore.FieldValue.serverTimestamp(),
        updatedAt: admin.firestore.FieldValue.serverTimestamp(),
      });
      ops += 1;
      archivedCount += 1;

      if (ops >= batchSize) {
        await batch.commit();
        batch = db.batch();
        ops = 0;
      }
    }

    if (ops > 0) {
      await batch.commit();
    }

    console.log(`Archived ${archivedCount} stale CampusFind item(s).`);
  }
);
