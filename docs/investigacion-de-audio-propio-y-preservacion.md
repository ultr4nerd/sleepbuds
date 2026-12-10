---
title: Investigación de audio propio y preservación
description: Evidencia y límites de la transferencia de audio a Sleepbuds II
read_when: Investigar capacidad respaldo o carga de sonidos personalizados
---

# Investigación de audio propio y preservación

Estado: investigación estática; no se han enviado consultas ni se ha transferido audio durante este spike. No se ha demostrado un respaldo de archivos ni una carga segura. Firmware 11.15.1: el dueño confirmó reproducción de sonidos existentes en ambos audífonos; eso no valida transferencia ni formato.

## Fuentes y alcance

- [SleepBuds2Revival: referencia de protocolo](https://github.com/chillee151/SleepBuds2Revival/blob/96b097d/PROTOCOL_REFERENCE.md) y [transferencia](https://github.com/chillee151/SleepBuds2Revival/blob/96b097d/sleepbuds/tumble.py). Es implementación experimental de terceros; su referencia dice que se probó con firmware 11.9.0, no con 11.15.1. El repositorio no declaraba licencia cuando se revisó; no se incorpora su código.
- Análisis local de la [APK Bose Sleep publicada por Bose](https://downloads.bose.com/health/sleep-app/bose-sleep.apk), versión reportada como 3.0.11 por la referencia. No se distribuye la APK ni su código. Los nombres de campos a continuación son observaciones del análisis, no documentación oficial del protocolo.

## Pista: consulta de capacidad

La app original interpreta una respuesta de propiedades del dispositivo TUMBLE con tamaño de cluster, clusters libres, capacidad total en clusters, máximo de clusters por archivo, límite de sonidos y límites de paquetes. Calcula bytes libres como tamaño del cluster multiplicado por clusters libres. La referencia comunitaria llama a la consulta `QUERY_DEVICE` (`01 03`); usa notificaciones de un control point BLE para las respuestas. Esto sugiere una consulta de capacidad, **no confirma las cifras reales ni garantiza ausencia de efectos secundarios** en firmware 11.15.1. Aunque conceptualmente consulta, enviar el comando requiere una escritura BLE; no se ha hecho en este spike.

El análisis de la app original también identifica una respuesta de propiedades de archivo que incluye tamaño, ID y atributos, no necesariamente el contenido. Ambas consultas son candidatas a un diagnóstico futuro; verificar codificación, tamaño, códigos de error y correlación de respuestas antes de usarlas. No registrar números de serie ni identificadores Bluetooth en datos públicos.

## Estimación condicional de audio

La herramienta comunitaria propone PCM crudo mono, 8192 muestras/s y 24 bits (tres bytes por muestra), un archivo por audífono. Si ese formato fuera correcto y no existiera compresión ni sobrecarga, son 24.576 bytes/s = 1.474.560 bytes/minuto (1,47 MB decimal) por audífono; 30 minutos serían 44.236.800 bytes (44,24 MB) por audífono. Un par con canales separados requeriría el doble en conjunto. Esto **no demuestra** la capacidad real, la duración máxima, la calidad, el tiempo de transferencia ni la compatibilidad del formato.

Para loops ambientales puede ser más práctico un clip corto, si se confirma que se repite sin interrupción. Para podcasts, capacidad, límite por archivo, transferencia y calidad son incógnitas. Música podría perder frecuencias por la baja frecuencia de muestreo propuesta; hay que escucharla.

## Transferencia y riesgos

La referencia propone crear entradas de sonido y archivo, transferir bloques con control de flujo y CRC, y finalizar. Describe también una orden de cancelación y una orden de eliminación. Crear, transferir, cancelar y borrar pueden alterar el almacenamiento o dejar datos parciales: no se debe asumir que cancelar revierte cambios o que CRC garantiza reproducción. La implementación estudiada no demuestra recuperación fiable frente a cortes, colisiones de ID, espacio insuficiente, versiones distintas, ni integridad del catálogo existente. Sus esperas de notificaciones también requieren revisión para evitar carreras y pérdidas de eventos. No implementar borrado o actualización de firmware como parte de este trabajo.

No identificamos en esa referencia un comando para extraer los bytes de audio ya almacenados. La lista de IDs y metadatos no es un respaldo de audio. La app anterior podría conservar archivos en caché; no se ha inspeccionado ningún dispositivo ni obtenido permiso para hacerlo. No borrar ni reinstalar una copia antigua de Bose Sleep.

## Propuesta de experimentos, todavía no ejecutados

1. Implementado: decodificador aislado de respuestas candidatas, probado con datos sintéticos (`swift test`); rechaza respuestas truncadas, errores, comandos ajenos y capacidades inconsistentes. No envía consultas BLE. Revisión y validación con hardware aún pendientes; la ausencia de una captura real limita la confianza en el formato.
2. Con consentimiento y audífonos cargados fuera de los oídos, consultar uno a la vez solo propiedades del dispositivo y quizá metadatos de archivo, registrando firmware, valores no identificables y respuestas. Confirmar si la consulta afecta reproducción o ajustes. No enviar comandos de creación, borrado, cancelación, transferencia ni firmware.
3. Investigar recuperación de sonidos originales y comportamiento de almacenamiento; establecer cómo detectar colisiones y qué hacer ante fallo. Si no existe respaldo o recuperación comprobables, explicitar que no hay garantía de preservar los sonidos.
4. Solo con una decisión informada y autorización posterior, valorar una prueba de transferencia de un clip propio corto, a volumen bajo, tras comprobar espacio y riesgos. Medir duración, velocidad, reproducción, bucle y estado de la biblioteca. No se ha aprobado ni ejecutado este paso.
