/*
TEMA 04 - EJERCICIO 02
Primer documento de una atención.
Ejecutar en mongosh, no en SSMS.
Base: DataSaludNoSQLTema04
La colección debe estar vacía al iniciar esta práctica.
*/

db = db.getSiblingDB("DataSaludNoSQLTema04");

/* Identificador de negocio único dentro de la colección. */
db.detalleAtenciones.createIndex(
  { atencionId: 1 },
  { unique: true }
);

/* Documento inicial */
db.detalleAtenciones.insertOne({
  atencionId: 1101,
  tipo: "CONSULTA",
  fecha: new Date("2026-10-01T00:00:00Z"),
  estado: "PENDIENTE",
  datos: {
    canal: "PRESENCIAL",
    minutosEspera: 20
  },
  etiquetas: ["CONSULTA", "PRESENCIAL"]
});

/* Comprobar inserción y unicidad */
db.detalleAtenciones.find({ atencionId: 1101 });
db.detalleAtenciones.countDocuments({ atencionId: 1101 });

/* Copiar el _id devuelto y sustituir el texto de ejemplo. */
 // db.detalleAtenciones.find({ _id: ObjectId("PEGA_EL_ID_REAL") });

/*
Esperado:
- acknowledged: true
- countDocuments: 1
- atencionId es la referencia de negocio.
- _id es el identificador generado por MongoDB.
- El índice unique evita repetir atencionId en esta colección.
*/
