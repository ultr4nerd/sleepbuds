---
id: ISS-0021
title: Consultar capacidad de forma explícita y limitada
kind: feature
status: in-progress
priority: P1
area: bluetooth
parent: ISS-0007
depends_on: []
created: 2026-12-10
updated: 2026-12-10
due:
owner: pi
branch:
estimate: M
tags: []
---

## Context
Diagnóstico experimental opt-in; solo QUERY_DEVICE, sin operaciones de archivos. Requiere validación de UI y hardware.

## Scope

## Acceptance criteria
- [x] Suscribirse antes de enviar solo consulta y manejar errores timeout y desconexión
- [x] Mostrar resultados individuales o error sin datos sensibles ni transferencias
- [x] Pasar pruebas automatizadas y compilar
- [ ] Comprobar manualmente en iPhone con ambos audífonos y registrar resultado

## Notes

## Log
- 2026-12-10 01:56 pi: started; plan in progress/ISS-0021.md
- 2026-12-10 01:56 pi: Plan: consulta opt-in con suscripción confirmada, estados independientes y timeout; prueba simulada y verificación manual posterior.
- 2026-12-10 01:58 pi: Implementada consulta individual con confirmación suscripción previa timeout y sin reintento hasta reconexión. Instalada en iPhone; falta prueba manual real.

## Outcome
<!-- filled by `backlog done`: what shipped, how it was verified, learnings, follow-ups -->
