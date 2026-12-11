import { Schema, model, type Types } from 'mongoose';

interface IImageUploadLimit {
  userId: Types.ObjectId;
  windowStartedAt: Date;
  expiresAt: Date;
  count: number;
}

const imageUploadLimitSchema = new Schema<IImageUploadLimit>(
  {
    userId: { type: Schema.Types.ObjectId, ref: 'User', required: true },
    windowStartedAt: { type: Date, required: true },
    expiresAt: { type: Date, required: true },
    count: { type: Number, required: true, default: 0 },
  },
  { timestamps: false },
);

imageUploadLimitSchema.index({ userId: 1, windowStartedAt: 1 }, { unique: true });
imageUploadLimitSchema.index({ expiresAt: 1 }, { expireAfterSeconds: 0 });

export const ImageUploadLimit = model<IImageUploadLimit>('ImageUploadLimit', imageUploadLimitSchema);
