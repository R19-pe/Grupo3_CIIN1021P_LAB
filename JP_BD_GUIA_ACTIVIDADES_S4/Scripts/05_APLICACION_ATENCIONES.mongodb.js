/*
TEMA 04 - EJERCICIO 05
Aplicación con código propio.
Ejecutar en mongosh. Colección: aplicacionAtenciones.
La inserción de cinco documentos debe ejecutarse una sola vez.
*/

db = db.getSiblingDB("DataSaludNoSQLTema04");

/* Índice único por identificador de negocio. */
db.aplicacionAtenciones.createIndex(
  { atencionId: 1 },
  { unique: true }
);

/* 1. Crear cinco documentos. */
db.aplicacionAtenciones.insertMany([
  {
    atencionId: 1105,
    tipo: "CONSULTA",
    estado: "PENDIENTE",
    datos: {
      canal: "VIRTUAL",
      minutosEspera: 35
    },
    etiquetas: ["REMOTO", "CONTROL"]
  },
  {
    atencionId: 1106,
    tipo: "CONTROL",
    estado: "PENDIENTE",
    datos: {
      canal: "PRESENCIAL",
      minutosEspera: 12
    },
    etiquetas: ["SEGUIMIENTO"]
  },
  {
    atencionId: 1107,
    tipo: "VACUNACION",
    estado: "PENDIENTE",
    datos: {
      dosis: 2,
      vacuna: "SIM-V"
    },
    etiquetas: ["PREVENCION"]
  },
  {
    atencionId: 1108,
    tipo: "LABORATORIO",
    estado: "PENDIENTE",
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
    datos: {
      canal: "PRUEBA"
    },
    etiquetas: ["PRUEBA"]
  }
]);

/* 2. Canal VIRTUAL y espera mayor que 30.
   Devolver solo atencionId, tipo y datos.minutosEspera; ocultar _id. */
db.aplicacionAtenciones.find(
  {
    "datos.canal": "VIRTUAL",
    "datos.minutosEspera": { $gt: 30 }
  },
  {
    _id: 0,
    atencionId: 1,
    tipo: 1,
    "datos.minutosEspera": 1
  }
);

/* 3. Agregar revisionRequerida solo a 1106. */
var actualiza1106 = db.aplicacionAtenciones.updateOne(
  { atencionId: 1106 },
  { $set: { "datos.revisionRequerida": true } }
);
print("Actualización 1106:");
printjson(actualiza1106);

db.aplicacionAtenciones.find({ atencionId: 1106 });

/* 4. Eliminar solo el documento 1199 si está en estado PRUEBA. */
var elimina1199 = db.aplicacionAtenciones.deleteOne({
  atencionId: 1199,
  estado: "PRUEBA"
});
print("Eliminación 1199:");
printjson(elimina1199);

/* 5. Exigir que el arreglo incluya REMOTO y CONTROL a la vez.
   $all permite que existan otras etiquetas adicionales. */
db.aplicacionAtenciones.find({
  etiquetas: { $all: ["REMOTO", "CONTROL"] }
});

/* 6. Verificar cuatro documentos finales. */
db.aplicacionAtenciones.find(
  {},
  { _id: 0 }
).sort({ atencionId: 1 });

db.aplicacionAtenciones.countDocuments({
  atencionId: { $in: [1105, 1106, 1107, 1108] }
});

db.aplicacionAtenciones.countDocuments({
  atencionId: 1199
});

/*
Esperado:
- La consulta virtual devuelve 1105.
- 1106 conserva canal y minutosEspera, y añade revisionRequerida=true.
- deleteOne elimina solo 1199.
- $all encuentra 1105.
- Conteo final = 4; 1199 = 0.
- Comparar manualmente 1105-1108 con la fuente SQL.
Manual oficial de $all:
https://www.mongodb.com/docs/manual/reference/operator/query/all/
*/
