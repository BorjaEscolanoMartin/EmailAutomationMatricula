from flask import Flask, render_template, request, redirect
import csv
import os

app = Flask(__name__)

FILE_NAME = "datos_formulario.csv"


@app.route("/", methods=["GET", "POST"])
def formulario():
    if request.method == "POST":
        nombre = request.form["nombre"]
        apellido = request.form["apellido"]
        nif = request.form["nif"]
        direccion = request.form["direccion"]
        correo = request.form["correo"]

        guardar_datos([nombre, apellido, nif, direccion, correo])

        return redirect("/")  # recarga el formulario

    return render_template("formulario.html")


def guardar_datos(datos):
    """Guarda los datos en un CSV acumulando registros"""
    escribir_cabecera = not os.path.exists(FILE_NAME)

    with open(FILE_NAME, "a", newline="", encoding="utf-8") as csvfile:
        writer = csv.writer(csvfile)

        if escribir_cabecera:
            writer.writerow(["Nombre", "Apellido", "NIF", "Dirección", "Correo"])

        writer.writerow(datos)


if __name__ == "__main__":
    app.run(debug=True)
