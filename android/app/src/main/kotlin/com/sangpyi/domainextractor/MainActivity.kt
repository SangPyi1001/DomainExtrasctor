package com.sangpyi.domainextractor

import android.content.Intent
import android.content.pm.PackageInfo
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.security.MessageDigest

class MainActivity : FlutterActivity() {
    private val INSTALLER_CHANNEL = "com.sangpyi.domainextractor/installer"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            INSTALLER_CHANNEL,
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "installApk" -> {
                    val path = call.argument<String>("path")
                    if (path == null) {
                        result.error("INVALID_ARG", "path is required", null)
                    } else {
                        installApk(path, result)
                    }
                }
                "canRequestInstall" -> result.success(canRequestPackageInstalls())
                "openInstallSettings" -> {
                    openInstallSettings(result)
                }
                "verifyApk" -> {
                    val path = call.argument<String>("path")
                    if (path == null) {
                        result.error("INVALID_ARG", "path is required", null)
                    } else {
                        verifyApk(path, result)
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun canRequestPackageInstalls(): Boolean {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            packageManager.canRequestPackageInstalls()
        } else {
            true
        }
    }

    /**
     * Opens the system "Install unknown apps" settings screen for this
     * application using the package-scoped URI (never grants silently).
     */
    private fun openInstallSettings(result: MethodChannel.Result) {
        runCatching {
            val intent = Intent(
                android.provider.Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                Uri.parse("package:$packageName"),
            )
            startActivity(intent)
            result.success(true)
        }.onFailure { e ->
            result.error("SETTINGS_FAILED", e.message, null)
        }
    }

    /**
     * Inspects the downloaded APK with Android's PackageManager and returns its
     * package id, versions, and signing-certificate fingerprint, plus whether
     * the certificate matches the currently installed app's certificate.
     */
    private fun verifyApk(path: String, result: MethodChannel.Result) {
        try {
            val apkFile = File(path)
            if (!apkFile.exists()) {
                result.error("NOT_FOUND", "APK file not found", null)
                return
            }

            val archiveInfo: PackageInfo? = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                packageManager.getPackageArchiveInfo(
                    apkFile.absolutePath,
                    PackageManager.PackageInfoFlags.of(PackageManager.GET_SIGNING_CERTIFICATES.toLong()),
                )
            } else {
                @Suppress("DEPRECATION")
                packageManager.getPackageArchiveInfo(
                    apkFile.absolutePath,
                    PackageManager.GET_SIGNING_CERTIFICATES,
                )
            }

            if (archiveInfo == null) {
                result.error("BAD_APK", "Could not parse APK", null)
                return
            }

            val apkPackage = archiveInfo.packageName
            val apkVersionCode = versionCodeOf(archiveInfo)
            val apkVersionName = archiveInfo.versionName ?: ""
            val apkCertSha256 = certSha256(archiveInfo)

            // Read installed app metadata to compare signing certificates.
            val installed: PackageInfo = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                packageManager.getPackageInfo(
                    packageName,
                    PackageManager.PackageInfoFlags.of(PackageManager.GET_SIGNING_CERTIFICATES.toLong()),
                )
            } else {
                @Suppress("DEPRECATION")
                packageManager.getPackageInfo(packageName, PackageManager.GET_SIGNING_CERTIFICATES)
            }
            val installedCertSha256 = certSha256(installed)

            result.success(
                mapOf(
                    "packageName" to apkPackage,
                    "versionCode" to apkVersionCode,
                    "versionName" to apkVersionName,
                    "certSha256" to apkCertSha256,
                    "installedCertSha256" to installedCertSha256,
                    "signatureMatches" to (apkCertSha256 != null && apkCertSha256 == installedCertSha256),
                ),
            )
        } catch (e: Exception) {
            result.error("VERIFY_FAILED", e.message, null)
        }
    }

    private fun versionCodeOf(pi: PackageInfo): Long {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            pi.longVersionCode
        } else {
            @Suppress("DEPRECATION")
            pi.versionCode.toLong()
        }
    }

    private fun certSha256(pi: PackageInfo): String? {
        val signingInfo = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            pi.signingInfo
        } else {
            @Suppress("DEPRECATION")
            null
        }
        val signature = if (signingInfo != null) {
            val apkSigs = if (signingInfo.hasMultipleSigners()) {
                signingInfo.apkContentsSigners
            } else {
                signingInfo.signingCertificateHistory
            }
            apkSigs.firstOrNull()?.toByteArray()
        } else {
            @Suppress("DEPRECATION")
            pi.signatures?.firstOrNull()?.toByteArray()
        } ?: return null

        val digest = MessageDigest.getInstance("SHA-256").digest(signature)
        return digest.joinToString("") { "%02x".format(it) }
    }

    private fun installApk(path: String, result: MethodChannel.Result) {
        runCatching {
            if (!canRequestPackageInstalls()) {
                result.error(
                    "PERMISSION_DENIED",
                    "Install from this source is not allowed",
                    null,
                )
                return
            }
            val apkFile = File(path)
            if (!apkFile.exists()) {
                result.error("NOT_FOUND", "APK file not found", null)
                return
            }
            val contentUri: Uri = FileProvider.getUriForFile(
                this,
                "$packageName.fileprovider",
                apkFile,
            )
            val intent = Intent(Intent.ACTION_VIEW).apply {
                setDataAndType(contentUri, "application/vnd.android.package-archive")
                addFlags(
                    Intent.FLAG_GRANT_READ_URI_PERMISSION or
                        Intent.FLAG_ACTIVITY_NEW_TASK,
                )
            }
            startActivity(intent)
            result.success(true)
        }.onFailure { e ->
            result.error("INSTALL_FAILED", e.message, null)
        }
    }
}
