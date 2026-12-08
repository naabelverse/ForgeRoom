const User = require('../models/User');
const Design = require('../models/Design');
const Image = require('../models/Image');
const Feedback = require('../models/Feedback');
const Otp = require('../models/Otp');
const SupportMessage = require('../models/SupportMessage');
const ApiUsage = require('../models/ApiUsage');
const Generation = require('../models/Generation');
const Payment = require('../models/Payment');
const AppEvent = require('../models/AppEvent');
const { logEvent } = require('./appEvents');

// Deletes a user's designs, app events, images, feedback, support messages and OTPs, then the user.
// Generations are deleted; API usage and payment rows are kept (cost and revenue
// totals) but unlinked from the user.
// Best-effort sequential deletes, no transaction; the user goes last so a
// failure part-way leaves an account that can be deleted again.
// Returns the number of designs removed.
async function deleteAccount(user, by = 'self') {
  const id = user._id;
  const designs = await Design.deleteMany({ userId: id });
  await Image.deleteMany({ userId: id });
  await Feedback.deleteMany({ userId: id });
  await SupportMessage.deleteMany({ userId: id });
  await Otp.deleteMany({ email: user.email });
  await Generation.deleteMany({ userId: id });
  await AppEvent.deleteMany({ userId: id });
  await ApiUsage.updateMany({ userId: id }, { $unset: { userId: 1 } });
  await Payment.updateMany({ userId: id }, { $unset: { userId: 1 } });
  await User.deleteOne({ _id: id });
  const n = designs.deletedCount || 0;
  logEvent(null, { type: 'account_deleted', meta: { by, designs: n } }); // no user id, name or email
  return n;
}

module.exports = { deleteAccount };
