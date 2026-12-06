
db = db.getSiblingDB("DataSaludNoSQLTema04");

// ======================================================
// EJERCICIO 04 - IMPORTACION SQL SERVER A MONGODB
// ======================================================

// 1. Crear indice unico
db.atencionesImportadas.createIndex(
    { atencionId: 1 },
    { unique: true }
);

// 2. JSON exportado desde SQL Server
var loteSQL = [
    {
        atencionId: 1101,
        establecimientoId: 1,
        fecha: "2026-10-01",
        tipo: "CONSULTA",
        duracionMinutos: 20,
        origen: "SQL_E04"
    },
    {
        atencionId: 1102,
        establecimientoId: 2,
        fecha: "2026-10-02",
        tipo: "CONTROL",
        duracionMinutos: 15,
        origen: "SQL_E04"
    },
    {
        atencionId: 1103,
        establecimientoId: 1,
        fecha: "2026-10-03",
        tipo: "VACUNACION",
        duracionMinutos: 10,
        origen: "SQL_E04"
    }
];

// 3. Validar cantidad de registros
if (loteSQL.length !== 3) {
    throw new Error("Se esperan exactamente tres atenciones.");
}

// 4. Importar mediante upsert
loteSQL.forEach(function(fila) {
    db.atencionesImportadas.updateOne(
        { atencionId: fila.atencionId },
        { $set: fila },
        { upsert: true }
    );
});

// 5. Verificar cantidad importada
print("CANTIDAD DE DOCUMENTOS IMPORTADOS:");

db.atencionesImportadas.countDocuments({
    origen: "SQL_E04"
});

// 6. Consultar documentos ordenados
print("DOCUMENTOS IMPORTADOS:");

db.atencionesImportadas.find(
    { origen: "SQL_E04" },
    { _id: 0 }
).sort({ atencionId: 1 });

// 7. Agregar atributo local a la atencion 1102
print("ENRIQUECIMIENTO LOCAL:");

db.atencionesImportadas.updateOne(
    { atencionId: 1102 },
    {
        $set: {
            "metadatos.canal": "VIRTUAL"
        }
    }
);

// Verificar el enriquecimiento
db.atencionesImportadas.find({
    atencionId: 1102
});

// 8. Repetir la importacion para comprobar
// que los datos locales no se pierden
print("SEGUNDA IMPORTACION:");

loteSQL.forEach(function(fila) {
    db.atencionesImportadas.updateOne(
        { atencionId: fila.atencionId },
        { $set: fila },
        { upsert: true }
    );
});

// 9. Comprobaciones finales
print("TOTAL FINAL:");

db.atencionesImportadas.countDocuments({
    origen: "SQL_E04"
});

print("ATENCION 1102 - VERIFICAR METADATOS:");

db.atencionesImportadas.find(
    { atencionId: 1102 }
);

print("VERIFICAR QUE 1104 NO FUE IMPORTADA:");

db.atencionesImportadas.countDocuments({
    atencionId: 1104
});

// 10. Ver todos los documentos finales
print("RESULTADO FINAL:");

db.atencionesImportadas.find(
    {},
    { _id: 0 }
).sort({ atencionId: 1 });

