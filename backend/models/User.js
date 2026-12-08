const mongoose = require('mongoose');
const bcrypt = require('bcryptjs');

const userSchema = new mongoose.Schema(
  {
    name: { type: String, required: true, trim: true, maxlength: 80 },
    email: {
      type: String,
      required: true,
      unique: true,
      lowercase: true,
      trim: true,
      match: [/^[^\s@]+@[^\s@]+\.[^\s@]+$/, 'Invalid email'],
    },
    passwordHash: { type: String, default: null },
    googleId: { type: String, default: null, index: true, sparse: true },
    avatarUrl: { type: String, default: null },
    role: { type: String, enum: ['user', 'admin'], default: 'user' },
    status: { type: String, enum: ['active', 'suspended'], default: 'active' },
    // Bumped when the password changes; tokens carrying an older version are
    // rejected, which signs out every other device.
    tokenVersion: { type: Number, default: 0 },
    proUntil: { type: Date, default: null }, // end of the current Pro pass
    // Extra designs an admin gave ("Give 1 design"), added to the quota until
    // bonusUntil: the end of the free month or Pro pass they were given in.
    bonusDesigns: { type: Number, default: 0 },
    bonusUntil: { type: Date, default: null },
    // Last time the app was open, and on what (set by touchActive).
    lastActiveAt: { type: Date, default: null, index: true },
    lastPlatform: { type: String, default: '' },
    lastAppVersion: { type: String, default: '' },
  },
  { timestamps: true }
);

userSchema.statics.hashPassword = function (plain) {
  return bcrypt.hash(plain, 10);
};

userSchema.methods.verifyPassword = function (plain) {
  if (!this.passwordHash) return Promise.resolve(false);
  return bcrypt.compare(plain, this.passwordHash);
};

userSchema.methods.toJSON = function () {
  const obj = this.toObject();
  obj.hasPassword = !!this.passwordHash;
  delete obj.passwordHash;
  delete obj.tokenVersion;
  delete obj.__v;
  return obj;
};

module.exports = mongoose.model('User', userSchema);
