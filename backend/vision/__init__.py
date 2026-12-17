
"""Análisis facial opcional con ONNX Runtime y suavizado temporal."""
from __future__ import annotations

from collections import deque
from pathlib import Path
from typing import Any
import threading

import numpy as np
import config


MAPA_EMOCIONES = {
    "angry": "enojo",
    "disgust": "enojo",
    "fear": "ansiedad",
    "happy": "felicidad",
    "sad": "tristeza",
    "surprise": "neutral",
    "neutral": "neutral",
}

ETIQUETAS_EMOCIONES = (
    "angry",
    "disgust",
    "fear",
    "happy",
    "sad",
    "surprise",
    "neutral",
)


class AnalizadorRostro:
    # The ONNX model and Haar detector are process-wide resources. Each user
    # session gets its own temporal history, but all sessions reuse this model.
    _modelo_lock = threading.Lock()
    _clasificador_compartido: Any = None
    _modelo_compartido: Any = None
    _nombre_entrada_compartido: str | None = None

    def __init__(self, historial: int = 5, umbral: float = 0.65):
        if historial < 1:
            raise ValueError("El historial debe ser mayor que cero.")
        if not 0.0 <= umbral <= 1.0:
            raise ValueError("El umbral debe estar entre 0 y 1.")

        self.historial: deque[tuple[str, float]] = deque(
            maxlen=historial
        )
        self.umbral = umbral
        self._clasificador: Any = None
        self._modelo_emocion: Any = None
        self._nombre_entrada: str | None = None

    def _cargar_modelo(self) -> None:
        """Carga una sola sesi?n ONNX compartida por el proceso."""
        cls = type(self)
        if cls._clasificador_compartido is not None and cls._modelo_compartido is not None:
            self._clasificador = cls._clasificador_compartido
            self._modelo_emocion = cls._modelo_compartido
            self._nombre_entrada = cls._nombre_entrada_compartido
            return

        with cls._modelo_lock:
            if cls._clasificador_compartido is None or cls._modelo_compartido is None:
                import cv2
                import onnxruntime as ort

                ruta_cascade = (
                    Path(cv2.__file__).parent
                    / "data"
                    / "haarcascade_frontalface_default.xml"
                )
                clasificador = cv2.CascadeClassifier(str(ruta_cascade))
                if clasificador.empty():
                    raise RuntimeError(
                        "No se pudo cargar el detector facial Haar."
                    )

                ruta_modelo = Path(config.FACE_EMOTION_MODEL_PATH)
                if not ruta_modelo.is_file():
                    raise FileNotFoundError(
                        f"No se encontr? el modelo facial: {ruta_modelo}"
                    )

                sesion = ort.InferenceSession(
                    str(ruta_modelo),
                    providers=["CPUExecutionProvider"],
                )
                entradas = sesion.get_inputs()
                salidas = sesion.get_outputs()

                if len(entradas) != 1 or len(salidas) != 1:
                    raise RuntimeError(
                        "El modelo ONNX tiene entradas o salidas inesperadas."
                    )

                forma_entrada = entradas[0].shape
                forma_salida = salidas[0].shape
                if len(forma_entrada) != 4 or forma_entrada[1:] != [1, 48, 48]:
                    raise RuntimeError(
                        f"Entrada ONNX incompatible: {forma_entrada}"
                    )
                if len(forma_salida) != 2 or forma_salida[1] != 7:
                    raise RuntimeError(
                        f"Salida ONNX incompatible: {forma_salida}"
                    )

                cls._clasificador_compartido = clasificador
                cls._modelo_compartido = sesion
                cls._nombre_entrada_compartido = entradas[0].name

        self._clasificador = cls._clasificador_compartido
        self._modelo_emocion = cls._modelo_compartido
        self._nombre_entrada = cls._nombre_entrada_compartido

    def analizar(self, frame: Any) -> dict[str, object]:
        salida: dict[str, object] = {
            "emocion": "neutral",
            "confianza": 0.0,
            "valida": False,
            "rostro_detectado": False,
            "fuente": "no_disponible",
        }

        if frame is None:
            self.historial.clear()
            return salida

        try:
            import cv2

            if self._clasificador is None or self._modelo_emocion is None:
                self._cargar_modelo()

            if (
                not isinstance(frame, np.ndarray)
                or frame.size == 0
                or frame.ndim != 3
                or frame.shape[2] != 3
            ):
                salida["fuente"] = "frame_invalido"
                self.historial.clear()
                return salida

            gris = cv2.cvtColor(frame, cv2.COLOR_BGR2GRAY)

            rostros = self._clasificador.detectMultiScale(
                gris,
                scaleFactor=1.1,
                minNeighbors=6,
                minSize=(80, 80),
            )

        except Exception:
            self.historial.clear()
            salida["fuente"] = "error_inicializacion_o_detector"
            return salida

        if len(rostros) != 1:
            self.historial.clear()
            salida["fuente"] = "sin_rostro_unico"
            return salida

        salida["rostro_detectado"] = True

        try:
            x, y, ancho, alto = map(int, rostros[0])
            cara = gris[y:y + alto, x:x + ancho]

            if cara.size == 0:
                self.historial.clear()
                salida["fuente"] = "recorte_vacio"
                return salida

            cara = cv2.resize(
                cara,
                (48, 48),
                interpolation=cv2.INTER_AREA,
            )

            # Debe coincidir con el preprocesamiento del entrenamiento.
            tensor = cara.astype(np.float32) / 255.0
            tensor = tensor[np.newaxis, np.newaxis, :, :]

            resultados = self._modelo_emocion.run(
                None,
                {self._nombre_entrada: tensor},
            )

            puntuaciones = np.asarray(
                resultados[0], dtype=np.float32
            )

            if puntuaciones.shape != (1, 7):
                salida["fuente"] = "modelo_onnx_incompatible"
                self.historial.clear()
                return salida

            puntuaciones = puntuaciones[0]

            if not np.all(np.isfinite(puntuaciones)):
                salida["fuente"] = "prediccion_no_finita"
                self.historial.clear()
                return salida

            # Softmax estable para convertir logits en puntuaciones.
            puntuaciones = puntuaciones - np.max(puntuaciones)
            probabilidades = np.exp(puntuaciones)
            suma = float(probabilidades.sum())

            if not np.isfinite(suma) or suma <= 0:
                salida["fuente"] = "probabilidades_invalidas"
                self.historial.clear()
                return salida

            probabilidades /= suma

            indice = int(np.argmax(probabilidades))
            dominante = ETIQUETAS_EMOCIONES[indice]
            confianza = float(probabilidades[indice])
            emocion = MAPA_EMOCIONES[dominante]

            salida["fuente"] = "onnx_runtime_local"

            if confianza < self.umbral:
                self.historial.clear()
                salida["confianza"] = round(confianza, 3)
                salida["fuente"] = "confianza_insuficiente"
                return salida

            self.historial.append((emocion, confianza))

            puntajes: dict[str, float] = {}
            for etiqueta, valor in self.historial:
                puntajes[etiqueta] = (
                    puntajes.get(etiqueta, 0.0) + valor
                )

            emocion_suave = max(
                puntajes, key=lambda clave: puntajes[clave]
            )
            confianza_suave = (
                puntajes[emocion_suave] / len(self.historial)
            )

            salida.update({
                "emocion": emocion_suave,
                "confianza": round(confianza_suave, 3),
                "valida": len(self.historial) >= 3,
            })

        except Exception:
            self.historial.clear()
            salida["fuente"] = "error_inferencia_onnx_runtime"

        return salida


_analizador = AnalizadorRostro()


def analizar_rostro(frame: Any) -> dict[str, object]:
    return _analizador.analizar(frame)


def detectar_emocion(frame: Any) -> str:
    return str(analizar_rostro(frame)["emocion"])
