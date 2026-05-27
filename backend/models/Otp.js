const mongoose = require('mongoose');
const bcrypt = require('bcryptjs');

const otpSchema = new mongoose.Schema(
  {
    email: { type: String, required: true, lowercase: true, trim: true, index: true },
    codeHash: { type: String, required: true },
    expiresAt: { type: Date, required: true, index: { expires: 0 } },
    verified: { type: Boolean, default: false },
    attempts: { type: Number, default: 0 },
  },
  { timestamps: true }
);

otpSchema.statics.hashCode = function (plain) {
  return bcrypt.hash(plain, 8);
};

otpSchema.methods.verifyCode = function (plain) {
  return bcrypt.compare(plain, this.codeHash);
};

module.exports = mongoose.model('Otp', otpSchema);
