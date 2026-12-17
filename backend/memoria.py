import sqlite3
from numpy.typing import NDArray
from typing import Any, cast
import config
import numpy as np
import json
import hashlib
import supabase
from numpy.linalg import norm

# ======================
# MODELO (se carga una vez)
# ======================
_modelo_embed = None
supabase = supabase.create_client(config.SUPABASE_URL, config.SUPABASE_KEY) 
def get_modelo():
    global _modelo_embed
    if _modelo_embed is None:
        if not config.EMBEDDING_MODEL_PATH.is_dir():
            return None
        try:
            from sentence_transformers import SentenceTransformer
        except ImportError:
            return None
        _modelo_embed = SentenceTransformer(str(config.EMBEDDING_MODEL_PATH), local_files_only=True)
    return _modelo_embed

def obtener_embedding(texto: str) -> NDArray[np.float32]:
    modelo = get_modelo()

    if modelo is not None:
        modelo: Any = get_modelo()
        embedding = np.asarray(
            modelo.encode(
                texto,
                convert_to_numpy=True,
                convert_to_tensor=False,
            ),
            dtype=np.float32,
        )
        return embedding

    vector: NDArray[np.float32] = np.zeros(
        128,
        dtype=np.float32,
    )

    for palabra in texto.lower().split():
        indice = (
            int(hashlib.sha256(palabra.encode("utf-8")).hexdigest(), 16)
            % len(vector)
        )
        vector[indice] += 1.0

    return vector


# ======================
# UTILIDADES
# ======================
def similitud(a: NDArray[np.float32], b: NDArray[np.float32]) -> float:
    denom = (norm(a) * norm(b))
    if denom == 0:
        return 0
    return np.dot(a, b) / denom





def conectar():
    crear_directorio = config.DB_PATH.parent
    crear_directorio.mkdir(parents=True, exist_ok=True)
    db = sqlite3.connect(config.DB_PATH, timeout=10)
    db.execute("PRAGMA busy_timeout = 10000")
    return db


# ======================
# CREAR TABLA
# ======================
def crear_tabla():
    respuesta = (supabase
                 .schema("gisam")
                 .create_table("memoria")
                 .if_not_exists()
                 .columns(
                    texto_usuario="TEXT",
                    usuario_id="TEXT DEFAULT 'default'",
                    emocion="TEXT",
                    cognicion="TEXT",
                    tipo_respuesta="INTEGER",
                    respuesta="TEXT",
                    confianza="REAL DEFAULT 0.5",
                    veces_usado="INTEGER DEFAULT 0",
                    embedding="TEXT",
                    created_at="TIMESTAMP DEFAULT CURRENT_TIMESTAMP",
                 ).execute())
    columnas = (supabase
                 .schema("gisam")
                 .table("memoria")
                 .select("name")
                 .execute()
                 )
    if "usuario_id" not in columnas:
        supabase.schema("gisam").execute("ALTER TABLE memoria ADD COLUMN usuario_id TEXT DEFAULT 'default'")


# ======================
# GUARDAR MEMORIA
# ======================
def guardar(
    texto: str,
    emocion: str,
    cognicion: str,
    tipo: int,
    respuesta: str,
    usuario: str = "default",
) -> None:

    embedding = obtener_embedding(texto).tolist()

    parametros: tuple[
        str,
        str,
        str,
        str,
        int,
        str,
        str,
    ] = (
        texto,
        usuario,
        emocion,
        cognicion,
        tipo,
        respuesta,
        json.dumps(embedding),
    )

    resultado = (supabase
                 .schema("gisam")
                 .table("memoria")
                 .insert(parametros)
                 .execute()
    )
    datos = resultado.data
    return datos


# ======================
# BÚSQUEDA SEMÁNTICA
# ======================
def buscar_similar(texto: str, umbral: float = 0.7):
    crear_tabla()
    

    emb_nuevo = obtener_embedding(texto)
    resultado = (supabase
        .schema("gisam")
        .table("memoria")
        .select("respuesta,embedding, veces_usado")
        .execute()
    )

    datos = resultado.data

    mejor_score = 0
    mejor_respuesta = None

    for respuesta, emb_str, uso in datos:
        try:
            emb_guardado = np.asarray(json.loads(emb_str), dtype=float)
        except (TypeError, ValueError, json.JSONDecodeError):
            continue
        # Un cambio de modelo puede producir embeddings de otra dimensión.
        if emb_guardado.shape != np.asarray(emb_nuevo).shape:
            continue

        score = similitud(emb_nuevo, emb_guardado)

        # memoria reforzada
        score += uso * 0.01

        if score > mejor_score and score > umbral:
            mejor_score = score
            mejor_respuesta = respuesta

    return mejor_respuesta


# ======================
# MEMORIA POR EMOCIÓN
# ======================
def buscar_por_emocion(emocion: str):
    crear_tabla()
    respuesta = (
        supabase
        .schema("gisam")
        .table("memoria")
        .eq("emocion", emocion)
        .order("veces_usado", desc=True)
        .limit(1)
    )

    

    r = respuesta.data()

    return r[0] if r else None


# ======================
# REFUERZO (aprendizaje)
# ======================
def incrementar_uso(respuesta: str):
    crear_tabla()
    resultado  = (supabase
                .schema("gisam")
                .update("memoria")
                .set({"veces_usado": supabase.raw("veces_usado + 1")})
                .eq("respuesta", respuesta)
                .execute()
                  )


# ======================
# DATASET PARA ML
# ======================
def cargar_datos():
    crear_tabla()
    resultado = (supabase
        .schema("gisam")
        .select("texto_usuario, emocion, cognicion, tipo_respuesta")
        .from_("memoria")
    ) 
    datos = resultado.data
    
    return datos
def obtener_historial(
    usuario: str | None = None,
    limite: int = 20,
) -> list[tuple[str, str, str]]:
    crear_tabla()

    if usuario is not None:
        parametros: tuple[str, int] = (usuario, limite)
        respuesta = (
            supabase
            .schema("gisam")
            .table("memoria")
            .eq("usuario_id", usuario)
            .order("id", desc=True)
            .limit(limite)
        ), parametros
    else:
        parametros2: tuple[int] = (limite,)
        respuesta = (
            supabase
            .schema("gisam")
            .table("memoria")
            .select("texto_usuario", "emocion", "respuesta")
            .execute()
        ), parametros2

    datos = cast(
        list[tuple[str, str, str]],
        respuesta[0].data,
    )

    return datos