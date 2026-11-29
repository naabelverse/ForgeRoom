const mongoose = require('mongoose');

// One row per admin write action, shown on the admin Activity log.
const auditLogSchema = new mongoose.Schema(
  {
    adminId: { type: mongoose.Schema.Types.ObjectId, ref: 'User', required: true },
    action: { type: String, required: true }, // e.g. user.suspend, announcement.create
    targetType: { type: String, default: '' },
    targetId: { type: String, default: '' },
    summary: { type: String, default: '', maxlength: 300 },
  },
  { timestamps: true }
);

auditLogSchema.index({ createdAt: -1 });

module.exports = mongoose.model('AuditLog', auditLogSchema);
