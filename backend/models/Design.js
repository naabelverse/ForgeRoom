const mongoose = require('mongoose');

const colorPaletteSchema = new mongoose.Schema(
  {
    name: { type: String, required: true },
    hex: { type: String, required: true },
  },
  { _id: false }
);

// A product the user can swap a piece for.
const alternativeSchema = new mongoose.Schema(
  {
    name: String,
    imageUrl: String,
    price: String,
    retailerLink: String,
    retailer: String,
  },
  { _id: false }
);

const furnitureItemSchema = new mongoose.Schema(
  {
    name: String,
    imageUrl: String,
    price: String,
    retailerLink: String,
    retailer: String,
    alternatives: [alternativeSchema],
    bought: { type: Boolean, default: false },
  },
  { _id: false }
);

// A thumbs up/down on the result, with optional reasons.
const ratingSchema = new mongoose.Schema(
  {
    value: { type: String, enum: ['up', 'down'] },
    reasons: [String],
    comment: { type: String, maxlength: 500 },
    ratedAt: Date,
  },
  { _id: false }
);

const designSchema = new mongoose.Schema(
  {
    userId: { type: mongoose.Schema.Types.ObjectId, ref: 'User', required: true, index: true },
    title: { type: String, default: 'Untitled Design' },
    roomType: String,
    style: String,
    description: String,
    dimensions: {
      lengthM: Number,
      widthM: Number,
      heightM: Number,
    },
    roomPhotoUrl: String,
    generatedImageUrl: String,
    vlmAnalysis: String,
    layoutRecommendations: [String],
    colorPalette: [colorPaletteSchema],
    decorationIdeas: [String],
    furniture: [furnitureItemSchema],
    budgetRm: { type: Number, min: 0 },
    isFavourite: { type: Boolean, default: false },
    rating: { type: ratingSchema, default: undefined },
  },
  { timestamps: true }
);

designSchema.index({ userId: 1, createdAt: -1 });

module.exports = mongoose.model('Design', designSchema);
