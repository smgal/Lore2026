import 'dart:typed_data';

/// Interface for objects that can be serialized to binary format.
/// Intended to mimic C++ struct memory layout serialization.
abstract class BinarySerializable {
  /// Returns the size in bytes required to serialize this object.
  int get binarySize;

  /// Writes the binary representation of this object to the [buffer] at [offset].
  void writeToBuffer(ByteData buffer, int offset);

  /// Reads the binary representation from the [buffer] at [offset] into this object.
  void readFromBuffer(ByteData buffer, int offset);

  /// Convenience method to convert this object to a [Uint8List].
  /// It creates a new buffer of [binarySize] and writes to it.
  Uint8List toBytes() {
    final buffer = ByteData(binarySize);
    writeToBuffer(buffer, 0);
    return buffer.buffer.asUint8List();
  }
}
