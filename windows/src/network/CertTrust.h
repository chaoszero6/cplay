#pragma once
#include <QSet>
#include <QString>

class QNetworkAccessManager;
class QUrl;

/**
 * Certificate trust for self-signed servers the user explicitly accepted
 * (spec 19.8). Trust is per host, never global: only requests to a host in
 * the set ignore TLS errors; every other host keeps normal validation.
 * Thread-safe: image loaders and playback threads read it.
 */
namespace CertTrust {
/** Replaces the whole set of trusted hosts (lower-case host names). */
void setHosts(const QSet<QString> &hosts);
/** Adds or removes one host. */
void setTrusted(const QString &host, bool trusted);
bool isTrusted(const QUrl &url);
/** Makes [nam] accept the TLS errors of trusted hosts, for every reply it makes. */
void install(QNetworkAccessManager *nam);
}
