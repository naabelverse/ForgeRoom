// Gives an existing account the admin role (the first admin; later ones are
// promoted from the admin console's Admins page).
//
// Usage (from the backend/ directory):
//   node scripts/makeAdmin.js someone@example.com
require('dotenv').config();
const dns = require('dns');
const mongoose = require('mongoose');
const User = require('../models/User');

// Some local resolvers can't answer Atlas SRV lookups.
dns.setServers(['8.8.8.8']);

async function run() {
  const email = String(process.argv[2] || '').toLowerCase().trim();
  if (!email) {
    console.error('Usage: node scripts/makeAdmin.js <email>');
    process.exit(1);
  }
  if (!process.env.MONGODB_URI) {
    console.error('MONGODB_URI is not set. Aborting.');
    process.exit(1);
  }
  await mongoose.connect(process.env.MONGODB_URI);
  const found = await User.findOne({ email }).select('passwordHash role');
  // Same rule as PATCH /api/admin/users/:id: the console signs in with email +
  // password only, so a Google-only account could never use admin access.
  const blocked = found && found.role !== 'admin' && !found.passwordHash;
  const user = found && !blocked
    ? await User.findByIdAndUpdate(found._id, { role: 'admin' }, { new: true })
    : null;
  await mongoose.disconnect();
  if (!found) {
    console.error(`No user with email ${email}`);
    process.exit(1);
  }
  if (blocked) {
    console.error(`${email} uses Google sign-in and has no password, so it can't sign in to the admin console. Register with email and password first.`);
    process.exit(1);
  }
  console.log(`[makeAdmin] ${user.name} <${user.email}> role=${user.role} status=${user.status}`);
}

run().catch((err) => {
  console.error(err);
  process.exit(1);
});
