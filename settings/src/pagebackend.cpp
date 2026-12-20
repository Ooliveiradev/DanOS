// SPDX-License-Identifier: MIT
#include "pagebackend.h"

#include "textscalebackend.h"
#include "updatesbackend.h"

namespace PageBackends
{
QObject *create(const QString &name, QObject *parent)
{
    if (name == QLatin1String("text-scale")) {
        return new TextScaleBackend(parent);
    }
    if (name == QLatin1String("updates")) {
        return new UpdatesBackend(parent);
    }
    return nullptr;
}
}
