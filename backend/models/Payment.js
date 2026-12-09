const mongoose = require('mongoose');

// One Pro pass purchase (or admin grant).
const paymentSchema = new mongoose.Schema(
  {
    userId: { type: mongoose.Schema.Types.ObjectId, ref: 'User' }, // unset when the account is deleted
    orderNumber: { type: String, required: true, unique: true },
    amount: { type: String, required: true }, // "9.90"
    status: { type: String, enum: ['pending', 'paid', 'failed', 'cancelled', 'refunded'], default: 'pending' },
    source: { type: String, enum: ['fpx', 'admin', 'direct_debit'], required: true },
    intentId: String,
    transactionId: String,
    exchangeReference: String,
    payerBankName: String,
    periodStart: Date,
    periodEnd: Date,
    carryOver: { type: Number, default: 0 }, // unused designs carried from the previous pass
    grantedBy: { type: mongoose.Schema.Types.ObjectId, ref: 'User' }, // admin grants only
    refundedAt: Date,
    refundedBy: { type: mongoose.Schema.Types.ObjectId, ref: 'User' }, // unset when Bayarcash reported it
  },
  { timestamps: true }
);

paymentSchema.index({ userId: 1, status: 1, periodEnd: -1 });

module.exports = mongoose.model('Payment', paymentSchema);
