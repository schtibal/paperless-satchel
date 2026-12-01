import 'dart:math';

/// The size of the text of tags in the cloud, before the text size of the device.
const minCloudSize = 14.0;
const maxCloudSize = 34.0;

/// How large a tag with [count] documents is, if tags have from [fewest] to
/// [most].
double cloudSize(int count, {required int fewest, required int most}) {
  if (most <= 0) return minCloudSize;
  // Nothing stands out.
  final share = fewest == most ? 0.5 : log(1 + count) / log(1 + most);
  return minCloudSize + share * (maxCloudSize - minCloudSize);
}
