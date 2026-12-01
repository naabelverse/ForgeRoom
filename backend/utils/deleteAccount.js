const User = require('../models/User');
const Design = require('../models/Design');
const Image = require('../models/Image');
const Feedback = require('../models/Feedback');
const Otp = require('../models/Otp');
const SupportMessage = require('../models/SupportMessage');
const ApiUsage = require('../models/ApiUsage');

// Deletes a user's designs, images, feedback, support messages and OTPs, then the user.
// API usage rows are kept for cost totals but unlinked from the user.
// Best-effort sequential deletes, no transaction; the user goes last so a
// failure part-way leaves an account that can be deleted again.
// Returns the number of designs removed.
async function deleteAccount(user) {
  const id = user._id;
  const designs = await Design.deleteMany({ userId: id });
  await Image.deleteMany({ userId: id });
  await Feedback.deleteMany({ userId: id });
  await SupportMessage.deleteMany({ userId: id });
  await Otp.deleteMany({ email: user.email });
  await ApiUsage.updateMany({ userId: id }, { $unset: { userId: 1 } });
  await User.deleteOne({ _id: id });
  return designs.deletedCount || 0;
}

module.exports = { deleteAccount };
