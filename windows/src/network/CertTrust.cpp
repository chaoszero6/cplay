#include "CertTrust.h"

#include <algorithm>

#include <QMetaObject>
#include <QMutex>
#include <QMutexLocker>
#include <QNetworkAccessManager>
#include <QNetworkReply>
#include <QPointer>
#include <QSslError>
#include <QUrl>

namespace {
using NamList = QList<QPointer<QNetworkAccessManager>>;

QMutex g_lock;
QSet<QString> g_hosts;
NamList g_managers; // every manager installed with install()

// A revoked host may still have a live, already verified connection in a manager's
// pool, and Qt would reuse it without another certificate check: drop the pools.
// Runs outside g_lock; each manager is reset in its own thread.
void resetConnections(const NamList &managers)
{
    for (const auto &nam : managers) {
        if (!nam) continue;
        QMetaObject::invokeMethod(nam.data(), [nam] { if (nam) nam->clearConnectionCache(); });
    }
}
}

namespace CertTrust {

void setHosts(const QSet<QString> &hosts)
{
    NamList toReset;
    {
        QMutexLocker l(&g_lock);
        QSet<QString> revoked = g_hosts;
        revoked.subtract(hosts);
        g_hosts = hosts;
        if (!revoked.isEmpty()) toReset = g_managers;
    }
    resetConnections(toReset);
}

void setTrusted(const QString &host, bool trusted)
{
    NamList toReset;
    {
        QMutexLocker l(&g_lock);
        if (host.isEmpty()) return;
        if (trusted) {
            g_hosts.insert(host.toLower());
        } else if (g_hosts.remove(host.toLower()) > 0) {
            toReset = g_managers;
        }
    }
    resetConnections(toReset);
}

bool isTrusted(const QUrl &url)
{
    QMutexLocker l(&g_lock);
    return !url.host().isEmpty() && g_hosts.contains(url.host().toLower());
}

void install(QNetworkAccessManager *nam)
{
    if (!nam) return;
    {
        QMutexLocker l(&g_lock);
        g_managers.erase(std::remove_if(g_managers.begin(), g_managers.end(),
                                        [](const QPointer<QNetworkAccessManager> &p) { return !p; }),
                         g_managers.end());
        g_managers << QPointer<QNetworkAccessManager>(nam);
    }
    // Direct: the handler must answer in the thread that emits the error
    QObject::connect(nam, &QNetworkAccessManager::sslErrors, nam,
                     [](QNetworkReply *reply, const QList<QSslError> &) {
                         // The host is checked per reply, so a redirect to another host is not trusted
                         if (isTrusted(reply->url())) reply->ignoreSslErrors();
                     },
                     Qt::DirectConnection);
}

}
