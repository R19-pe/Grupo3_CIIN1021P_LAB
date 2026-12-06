/*
TEMA 04 - EJERCICIO 03
CRUD y atributos variables.
Ejecutar en mongosh después del Ejercicio 02.
IMPORTANTE: insertMany se ejecuta una sola vez por colección.
*/

db = db.getSiblingDB("DataSaludNoSQLTema04");

/* Paso 1. Agregar cuatro documentos de distintos tipos de atención. */
db.detalleAtenciones.insertMany([
  {
    atencionId: 1102,
    tipo: "CONTROL",
    estado: "PENDIENTE",
    fecha: new Date("2026-10-02T00:00:00Z"),
    datos: {
      canal: "VIRTUAL",
      minutosEspera: 35
    },
    etiquetas: ["SEGUIMIENTO", "REMOTO"]
  },
  {
    atencionId: 1103,
    tipo: "VACUNACION",
    estado: "PENDIENTE",
    fecha: new Date("2026-10-03T00:00:00Z"),
    datos: {
      dosis: 2,
      vacuna: "SIM-V"
    },
    etiquetas: ["PREVENCION", "VACUNACION"]
  },
  {
    atencionId: 1104,
    tipo: "LABORATORIO",
    estado: "PENDIENTE",
    fecha: new Date("2026-10-04T00:00:00Z"),
    datos: {
      prueba: "SIM-GLU",
      valor: 95,
      unidad: "mg/dL"
    },
    etiquetas: ["LABORATORIO"]
  },
  {
    atencionId: 1199,
    tipo: "CONSULTA",
    estado: "PRUEBA",
    fecha: new Date("2026-10-09T00:00:00Z"),
    datos: {
      canal: "PRUEBA"
    },
    etiquetas: ["PRUEBA"]
  }
]);

/* Paso 2. Consultas reutilizando filtros conocidos. */
db.detalleAtenciones.find({
  "datos.minutosEspera": { $gt: 30 }
});

db.detalleAtenciones.find({
  etiquetas: "REMOTO"
});

/* TODO E03-T1 resuelto: CONTROL con espera mayor que 30.
   Proyecta solo atencionId y tipo; oculta _id. */
db.detalleAtenciones.find(
  {
    tipo: "CONTROL",
    "datos.minutosEspera": { $gt: 30 }
  },
  {
    _id: 0,
    atencionId: 1,
    tipo: 1
  }
);

/* TODO E03-T2 resuelto: actualizar 1102 sin reemplazar el objeto datos. */
var primeraActualizacion = db.detalleAtenciones.updateOne(
  { atencionId: 1102 },
  {
    $set: {
      estado: "REVISADA",
      "datos.revisionRequerida": true
    }
  }
);
print("Primera actualización:");
printjson(primeraActualizacion);

/* Repetir exactamente: matchedCount=1 y modifiedCount=0 si ya estaba actualizado. */
var segundaActualizacion = db.detalleAtenciones.updateOne(
  { atencionId: 1102 },
  {
    $set: {
      estado: "REVISADA",
      "datos.revisionRequerida": true
    }
  }
);
print("Segunda actualización:");
printjson(segundaActualizacion);

/* Intentar actualizar ID inexistente, sin upsert. */
var actualizacionInexistente = db.detalleAtenciones.updateOne(
  { atencionId: 9999 },
  {
    $set: {
      estado: "REVISADA",
      "datos.revisionRequerida": true
    }
  }
);
print("Actualización de 9999:");
printjson(actualizacionInexistente);

/* TODO E03-T3 resuelto: eliminar solo el documento de prueba 1199. */
var eliminacion = db.detalleAtenciones.deleteOne({
  atencionId: 1199,
  estado: "PRUEBA"
});
print("Eliminación de 1199:");
printjson(eliminacion);

/* Paso 3. Comprobar estado final. */
db.detalleAtenciones.find({ atencionId: 1102 });

db.detalleAtenciones.countDocuments({
  atencionId: { $in: [1101, 1102, 1103, 1104] }
});

db.detalleAtenciones.countDocuments({
  atencionId: 1199
});

/*
Resultado esperado:
- 1102: estado REVISADA; canal VIRTUAL; minutosEspera 35;
  revisionRequerida true.
- IDs 1101 a 1104: 4 documentos.
- ID 1199: 0 documentos.
- Actualización repetida: matchedCount 1, modifiedCount 0.
- ID 9999 inexistente: matchedCount 0, modifiedCount 0.

TODO E03-T4 - Revisión de documento recibido:
{ tipo: "CONTROL", datos: { minutosEspera: 15 } }

No insertar. Faltan como mínimo atencionId y estado; solicitar al origen
el identificador real y el estado documental. También contrastar fecha
y etiquetas con el contrato de datos de la colección. No inventar ID.
*/
