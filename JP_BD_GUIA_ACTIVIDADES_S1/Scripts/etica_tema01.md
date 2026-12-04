# Etica y responsabilidad profesional - Tema 01

**Curso:** Base de Datos Avanzadas y Big Data  
**Tema:** Fundamentos avanzados de bases de datos relacionales  
**Equipo:** Trabajo individual  
**Integrantes:** Rodrigo Ismael Santiago Morales  
**Seccion y fecha:** [Seccion] - 04/12/2026

## Paso 2. Dos situaciones reales

| Campo | Situacion A | Situacion B |
|---|---|---|
| Que paso (2 lineas, solo lo que dice la fuente) | Se difundieron en redes sociales imagenes de la historia clinica de Shakira. La Clinica Delgado informo que identifico e inicio un proceso sancionador contra responsables. | Se ofrecio en un foro de internet una supuesta base atribuida al Minsa con cerca de 44 mil registros de pacientes. La autenticidad y el origen debian ser verificados. |
| Quienes resultaron afectados | La paciente cuya informacion medica fue difundida. | Los pacientes cuyos datos podrian estar incluidos en la base ofrecida, si fueran autenticos. |
| Principio del Codigo que se vulnero (articulo) | Reserva de la informacion (Art. 45, inciso c), segun la referencia de la guia. | Reserva de la informacion (Art. 45, inciso c), si se confirma el acceso o divulgacion no autorizados. |
| Control tecnico que habria reducido el riesgo | Acceso por roles con privilegios minimos y registro de auditoria de accesos a historias clinicas. | Cifrado, acceso restringido por roles y auditoria de accesos a las bases de datos. |
| Dato de la fuente que no esta confirmado | La noticia no detalla el mecanismo tecnico mediante el cual se obtuvo y difundio la historia clinica. | No estaba confirmado que la base ofrecida proviniera del Minsa ni que todos los registros fueran autenticos. |

**Fuentes:**  
- A: RPP, *Clinica Delgado anuncia que identifico e inicio proceso sancionador por filtracion de informacion medica de Shakira*, 17 de febrero de 2025. https://rpp.pe/peru/actualidad/shakira-en-lima-clinica-delgado-anuncia-que-identifico-e-inicio-proceso-sancionador-por-filtracion-de-informacion-medica-noticia-1616825  
- B: RPP, *Minsa: hacker vende datos privados de 44 mil pacientes*, 18 de agosto de 2022. https://rpp.pe/peru/actualidad/minsa-hacker-vende-datos-privados-de-44-mil-pacientes-noticia-1425567  
- Para precisar la incertidumbre sobre la base atribuida al Minsa, la Alerta Integrada de Seguridad Digital N.° 224-2022 recomienda verificar si los datos ofrecidos corresponden a una filtracion o son falsos: https://cdn.www.gob.pe/uploads/document/file/3524938/Alerta%20integrada%20de%20seguridad%20digital%20N%C2%B0%20224-2022-CNSD%20.pdf.pdf

## Paso 3. Un dilema, una decision

**Dilema elegido:** 2.

- **Decision:** No eliminariamos el registro de 240 minutos; lo clasificariamos como OBSERVADO y solicitariamos su revision antes de decidir si corresponde a un error o a una atencion real.
- **Principio que la respalda:** Veracidad (Art. 27, inciso a) y competencia profesional (Art. 33), segun la referencia de la guia.
- **Consecuencia y para quien:** Se evita alterar los indicadores y se conserva la informacion hasta verificarla, protegiendo la confiabilidad de los reportes y las decisiones que se tomen con ellos.
