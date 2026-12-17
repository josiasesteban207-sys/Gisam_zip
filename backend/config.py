import logging
import os
from pathlib import Path

import json
from dotenv import load_dotenv
from supabase import create_client, Client

load_dotenv()
GEMINI_API_KEY=os.getenv('GEMINI_API_KEY','')
SUPABASE_URL = os.getenv("SUPABASE_URL", "").strip()
SUPABASE_KEY=os.getenv('SUPABASE_KEY','')
GEMINI_MODEL=os.getenv('GEMINI_MODEL', 'gemini-3.5-flash-lite').strip() or 'gemini-3.5-flash-lite'
FACE_EMOTION_MODEL_PATH = Path(
    os.getenv(
        "FACE_EMOTION_MODEL_PATH",
        str(Path(__file__).resolve().parent / "models" / "face_emotion.onnx"),
    )
).expanduser().resolve()
supabase_client: Client = create_client(
    SUPABASE_URL,
    SUPABASE_KEY
)

def obtener_cliente_usuario(access_token: str) -> Client:
    """Crea un cliente asociado a la sesión autenticada."""
    if not access_token:
        raise ValueError("No se recibió el token de autenticación.")

    cliente = create_client(SUPABASE_URL, SUPABASE_KEY)
    cliente.postgrest.auth(access_token)

    return cliente

def obtener_historial(
    usuario_id: str,
    limite: int = 20
) -> list[dict[str, str]]:
    """
    Recupera únicamente la memoria del usuario autenticado.

    IMPORTANTE:
    usuario_id debe proceder de la identidad validada por FastAPI,
    nunca directamente de un dato enviado por Flutter.
    """

    if not usuario_id:
        raise ValueError("Se necesita un usuario autenticado.")

    limite = max(1, min(limite, 50))

    respuesta = (
        supabase_client
        .schema("gisam")
        .table("memoria")
        .select("texto_usuario, respuesta, emocion, created_at")
        .eq("usuario_id", usuario_id)
        .order("created_at", desc=True)
        .limit(limite)
        .execute()
    )

    # La consulta trae los registros más recientes.
    # Los invertimos para entregarlos en orden cronológico.
    registros = list(reversed(respuesta.data or []))

    return [
        {
            "usuario": registro.get("texto_usuario") or "",
            "respuesta": registro.get("respuesta") or "",
            "emocion": registro.get("emocion") or "",
        }
        for registro in registros
    ]
def construir_prompt(
        texto:str,
        emocion:str,
        historial:list[dict[str,str]]
) -> str:
    contexto = json.dumps(
        historial,
        ensure_ascii=False,
        indent=2
    )

   
    prompt = f"""
Eres un asistente de apoyo emocional empático y humano.

No diagnosticas trastornos mentales ni sustituyes a un psicólogo,
psiquiatra u otro profesional de la salud mental.
Estado emocional detectado: {emocion}

Conversación previa:
{contexto}

Usuario: {texto}

Responde de forma natural, cálida y empática.

Primero intenta comprender cómo se siente el usuario y valida sus emociones.

Después, ofrece consejos prácticos y estrategias adecuadas para manejar
la situación y la emoción detectada.

Adapta la respuesta al contexto específico del usuario y evita repetir
frases genéricas.

Si la situación requiere apoyo profesional, recomienda buscar ayuda de
un psicólogo, terapeuta u otro profesional cualificado.

Si el usuario solicita ayuda profesional, utiliza la información de
ubicación disponible en el sistema para orientar la búsqueda de recursos
adecuados.

No inventes información sobre profesionales, instituciones o recursos.

Utiliza el contexto de conversaciones anteriores únicamente para mantener
la continuidad de la conversación.

No guardes información directamente en la base de datos. La aplicación
se encargará de gestionar la memoria y el almacenamiento de la conversación.

Da una respuesta útil, segura, humana y empática.
"""

    return prompt