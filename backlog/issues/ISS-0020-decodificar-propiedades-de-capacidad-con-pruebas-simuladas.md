---
id: ISS-0020
title: Decodificar propiedades de capacidad con pruebas simuladas
kind: feature
status: done
priority: P1
area: testing
parent: ISS-0007
depends_on: []
created: 2026-12-10
updated: 2026-12-10
due:
owner:
branch:
estimate: M
tags: []
---

## Context
Preparar decodificador aislado sin comandos BLE ni contacto con dispositivos; el protocolo es experimental.

## Scope

## Acceptance criteria
- [x] Decodificar respuesta candidata y rechazar respuestas inválidas o truncadas
- [x] Probar con datos sintéticos límites errores y variantes
- [x] Ejecutar pruebas automatizadas sin Bluetooth y documentar incertidumbre

## Notes

## Log
- 2026-12-10 01:37 pi: started; plan in progress/ISS-0020.md
- 2026-12-10 01:37 pi: Plan: verificar formato candidato, crear decodificador sin BLE, añadir pruebas sintéticas y ejecutarlas en simulador.
- 2026-12-10 01:39 pi: Decodificador aislado y 7 pruebas XCTest con datos sintéticos; sin llamadas Bluetooth ni integración en UI.
- 2026-12-10 01:39 pi: verify passed: swift test && xcodegen generate && xcodebuild -project SleepbudsApp.xcodeproj -scheme SleepbudsApp -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO build
- 2026-12-10 01:39 pi: done: Decodificador candidato aislado y 7 pruebas sintéticas: respuestas incompletas, comandos ajenos, errores, capacidad i...

## Outcome
Decodificador candidato aislado y 7 pruebas sintéticas: respuestas incompletas, comandos ajenos, errores, capacidad inválida y límites. Sin BLE ni hardware; protocolo pendiente de revisión y validación real. swift test y compilación iOS verificados.
