// SPDX-License-Identifier: MIT
#include "pagebackend.h"

#include "textscalebackend.h"

namespace PageBackends
{
QObject *create(const QString &name, QObject *parent)
{
    if (name == QLatin1String("text-scale")) {
        return new TextScaleBackend(parent);
    }
    return nullptr;
}
}
