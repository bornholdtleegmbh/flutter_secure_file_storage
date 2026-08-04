import CryptoKit
import Flutter
import UIKit

public final class FlutterSecureFileStoragePlugin: NSObject, FlutterPlugin {
  public static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(
      name: "com.icapps.flutter_secure_file_storage",
      binaryMessenger: registrar.messenger()
    )
    let instance = FlutterSecureFileStoragePlugin()
    registrar.addMethodCallDelegate(instance, channel: channel)
  }

  public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    if call.method == "isSupported" {
      result(true)
      return
    }

    guard let arguments = call.arguments as? [String: Any] else {
      result(FlutterError(code: "error", message: "data or format error", details: nil))
      return
    }

    switch call.method {
    case "encrypt":
      encrypt(
        key: arguments["key"] as! FlutterStandardTypedData,
        value: arguments["value"] as! FlutterStandardTypedData,
        result: result
      )
    case "decrypt":
      decrypt(
        key: arguments["key"] as! FlutterStandardTypedData,
        value: arguments["value"] as! FlutterStandardTypedData,
        iv: arguments["iv"] as! FlutterStandardTypedData,
        result: result
      )
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func encrypt(
    key: FlutterStandardTypedData,
    value: FlutterStandardTypedData,
    result: @escaping FlutterResult
  ) {
    var iv = [UInt8](repeating: 0, count: 16)
    let randomResult = SecRandomCopyBytes(kSecRandomDefault, iv.count, &iv)

    guard randomResult == errSecSuccess else {
      result(FlutterError(code: "error", message: "failed to generate iv", details: nil))
      return
    }

    do {
      let sealedBox = try AES.GCM.seal(
        value.data,
        using: SymmetricKey(data: key.data),
        nonce: AES.GCM.Nonce(data: iv)
      )

      var encryptedData = sealedBox.ciphertext
      encryptedData.append(sealedBox.tag)

      result([
        "iv": FlutterStandardTypedData(bytes: Data(iv)),
        "value": FlutterStandardTypedData(bytes: encryptedData),
      ])
    } catch {
      result(FlutterError(code: "error", message: "Encryption failed", details: nil))
    }
  }

  private func decrypt(
    key: FlutterStandardTypedData,
    value: FlutterStandardTypedData,
    iv: FlutterStandardTypedData,
    result: @escaping FlutterResult
  ) {
    guard value.data.count >= 16 else {
      result(FlutterError(code: "error", message: "Decryption failed: invalid encrypted data", details: nil))
      return
    }

    let ciphertext = value.data.dropLast(16)
    let tag = value.data.suffix(16)

    do {
      let sealedBox = try AES.GCM.SealedBox(
        nonce: AES.GCM.Nonce(data: iv.data),
        ciphertext: ciphertext,
        tag: tag
      )
      let decryptedData = try AES.GCM.open(sealedBox, using: SymmetricKey(data: key.data))
      result(FlutterStandardTypedData(bytes: decryptedData))
    } catch {
      result(FlutterError(code: "error", message: "Decryption failed: \(error)", details: nil))
    }
  }
}
