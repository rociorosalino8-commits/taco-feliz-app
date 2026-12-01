<%@page import="java.io.*"%>
<%@page import="java.nio.file.*"%>
<%@page import="java.sql.*"%>
<%@page import="jakarta.servlet.http.Part"%>
<%@page import="com.tacofeliz.conexion.Conexion"%>
<%@page contentType="text/html" pageEncoding="UTF-8"%>
<%
    request.setCharacterEncoding("UTF-8");
    String mensaje = null;
    String tipoAlerta = "success";

    // 1. Cambiar estado Disponible / Agotado o Eliminar platillo (POST normal desde la tabla)
    if ("POST".equalsIgnoreCase(request.getMethod())) {
        String accionNormal = request.getParameter("accion");

        if ("cambiar_estado".equals(accionNormal)) {
            String idStr = request.getParameter("id");
            String estadoActualStr = request.getParameter("estado_actual");

            Connection conUpdate = null;
            PreparedStatement pstmtUpdate = null;
            try {
                int idPlatillo = Integer.parseInt(idStr);
                boolean estadoActual = Boolean.parseBoolean(estadoActualStr);
                boolean nuevoEstado = !estadoActual;

                conUpdate = Conexion.conectar();
                if (conUpdate != null) {
                    String sqlUpdate = "UPDATE dbo.platillos SET estado_agotado = ? WHERE id_platillo = ?";
                    pstmtUpdate = conUpdate.prepareStatement(sqlUpdate);
                    pstmtUpdate.setBoolean(1, nuevoEstado);
                    pstmtUpdate.setInt(2, idPlatillo);

                    int filas = pstmtUpdate.executeUpdate();
                    if (filas > 0) {
                        mensaje = nuevoEstado
                            ? "El platillo se marcó como Agotado."
                            : "El platillo se marcó como Disponible.";
                    } else {
                        mensaje = "No se encontró el platillo para actualizar su estado.";
                        tipoAlerta = "warning";
                    }
                } else {
                    mensaje = "Error de conexión con la base de datos.";
                    tipoAlerta = "danger";
                }
            } catch (Exception e) {
                mensaje = "Error al cambiar el estado: " + e.getMessage();
                tipoAlerta = "danger";
            } finally {
                if (pstmtUpdate != null) try { pstmtUpdate.close(); } catch (SQLException ex) {}
                if (conUpdate != null) try { conUpdate.close(); } catch (SQLException ex) {}
            }
        } else if ("eliminar_platillo".equals(accionNormal)) {
            String idStr = request.getParameter("id");

            Connection conDelete = null;
            PreparedStatement pstmtDelete = null;
            try {
                int idPlatillo = Integer.parseInt(idStr);

                conDelete = Conexion.conectar();
                if (conDelete != null) {
                    String sqlDelete = "DELETE FROM dbo.platillos WHERE id_platillo = ?";
                    pstmtDelete = conDelete.prepareStatement(sqlDelete);
                    pstmtDelete.setInt(1, idPlatillo);

                    int filas = pstmtDelete.executeUpdate();
                    if (filas > 0) {
                        mensaje = "Platillo eliminado correctamente de la base de datos.";
                    } else {
                        mensaje = "No se encontró el platillo para eliminar.";
                        tipoAlerta = "warning";
                    }
                } else {
                    mensaje = "Error de conexión con la base de datos.";
                    tipoAlerta = "danger";
                }
            } catch (Exception e) {
                mensaje = "Error al eliminar el platillo: " + e.getMessage();
                tipoAlerta = "danger";
            } finally {
                if (pstmtDelete != null) try { pstmtDelete.close(); } catch (SQLException ex) {}
                if (conDelete != null) try { conDelete.close(); } catch (SQLException ex) {}
            }
        }
    }

    // 2. Guardar nuevo platillo o Editar platillo existente (POST multipart/form-data)
    if ("POST".equalsIgnoreCase(request.getMethod()) && request.getContentType() != null && request.getContentType().toLowerCase().startsWith("multipart/")) {
        try {
            Part parteAccion = request.getPart("accion");
            String accion = parteAccion != null ? leerTextoPart(parteAccion) : "";

            if ("guardar_platillo".equals(accion) || "editar_platillo".equals(accion)) {
                String nombre = leerTextoPart(request.getPart("nombre"));
                String ingredientes = leerTextoPart(request.getPart("ingredientes"));
                String precioStr = leerTextoPart(request.getPart("precio")).replace(",", ".");
                String categoria = leerTextoPart(request.getPart("categoria"));
                String diaDisponible = leerTextoPart(request.getPart("dia_disponible"));
                boolean estadoAgotado = request.getPart("estado_agotado") != null;

                if (nombre.isEmpty()) {
                    throw new IllegalArgumentException("El nombre del platillo es obligatorio.");
                }
                double precio = Double.parseDouble(precioStr);
                if (precio < 0) {
                    throw new IllegalArgumentException("El precio no puede ser negativo.");
                }

                String fotoActual = leerTextoPart(request.getPart("foto_actual"));
                String urlFotoFinal = (fotoActual != null) ? fotoActual : "";

                Part parteFoto = request.getPart("foto_platillo");
                if (parteFoto != null && parteFoto.getSize() > 0) {
                    String nombreSubido = parteFoto.getSubmittedFileName();
                    String nombreOriginal = (nombreSubido != null && !nombreSubido.isEmpty())
                            ? Paths.get(nombreSubido).getFileName().toString()
                            : "foto.jpg";

                    String extension = "";
                    int puntoIdx = nombreOriginal.lastIndexOf('.');
                    if (puntoIdx > 0) {
                        extension = nombreOriginal.substring(puntoIdx).toLowerCase();
                    }

                    if (!extension.matches("\\.(jpg|jpeg|png|webp|gif)")) {
                        throw new IllegalArgumentException("Solo se permiten imágenes JPG, JPEG, PNG, WEBP o GIF.");
                    }

                    String baseNombre = (puntoIdx > 0 ? nombreOriginal.substring(0, puntoIdx) : nombreOriginal)
                            .replaceAll("[^a-zA-Z0-9_-]", "_");
                    if (baseNombre.isEmpty()) {
                        baseNombre = "platillo";
                    }
                    String nombreArchivoFinal = System.currentTimeMillis() + "_" + baseNombre + extension;

                    String rutaCarpetaImages = application.getRealPath("/images");
                    if (rutaCarpetaImages == null) {
                        String basePath = application.getRealPath("/");
                        rutaCarpetaImages = (basePath != null ? basePath : "") + File.separator + "images";
                    }

                    File carpetaImages = new File(rutaCarpetaImages);
                    if (!carpetaImages.exists()) {
                        carpetaImages.mkdirs();
                    }

                    File archivoDestino = new File(carpetaImages, nombreArchivoFinal);
                    try (InputStream input = parteFoto.getInputStream()) {
                        Files.copy(input, archivoDestino.toPath(), StandardCopyOption.REPLACE_EXISTING);
                    }

                    urlFotoFinal = "images/" + nombreArchivoFinal;
                }

                Connection conDb = null;
                PreparedStatement pstmtDb = null;
                try {
                    conDb = Conexion.conectar();
                    if (conDb != null) {
                        if ("guardar_platillo".equals(accion)) {
                            String sqlInsert = "INSERT INTO dbo.platillos (nombre, ingredientes, precio, categoria, dia_disponible, url_foto, estado_agotado) VALUES (?, ?, ?, ?, ?, ?, ?)";
                            pstmtDb = conDb.prepareStatement(sqlInsert);
                            pstmtDb.setString(1, nombre);
                            pstmtDb.setString(2, ingredientes);
                            pstmtDb.setDouble(3, precio);
                            pstmtDb.setString(4, categoria);
                            pstmtDb.setString(5, diaDisponible);
                            pstmtDb.setString(6, urlFotoFinal);
                            pstmtDb.setBoolean(7, estadoAgotado);

                            int filas = pstmtDb.executeUpdate();
                            if (filas > 0) {
                                mensaje = "Platillo agregado correctamente a la base de datos.";
                            } else {
                                mensaje = "No se pudo guardar el platillo.";
                                tipoAlerta = "warning";
                            }
                        } else {
                            int idPlatillo = Integer.parseInt(leerTextoPart(request.getPart("id_platillo")));
                            String sqlUpdate = "UPDATE dbo.platillos SET nombre = ?, ingredientes = ?, precio = ?, categoria = ?, dia_disponible = ?, url_foto = ?, estado_agotado = ? WHERE id_platillo = ?";
                            pstmtDb = conDb.prepareStatement(sqlUpdate);
                            pstmtDb.setString(1, nombre);
                            pstmtDb.setString(2, ingredientes);
                            pstmtDb.setDouble(3, precio);
                            pstmtDb.setString(4, categoria);
                            pstmtDb.setString(5, diaDisponible);
                            pstmtDb.setString(6, urlFotoFinal);
                            pstmtDb.setBoolean(7, estadoAgotado);
                            pstmtDb.setInt(8, idPlatillo);

                            int filas = pstmtDb.executeUpdate();
                            if (filas > 0) {
                                mensaje = "Platillo actualizado correctamente.";
                            } else {
                                mensaje = "No se encontró el platillo para actualizar.";
                                tipoAlerta = "warning";
                            }
                        }
                    } else {
                        mensaje = "Error de conexión con la base de datos.";
                        tipoAlerta = "danger";
                    }
                } finally {
                    if (pstmtDb != null) try { pstmtDb.close(); } catch (SQLException ex) {}
                    if (conDb != null) try { conDb.close(); } catch (SQLException ex) {}
                }
            }
        } catch (NumberFormatException e) {
            mensaje = "Verifica que el precio sea un número válido.";
            tipoAlerta = "danger";
        } catch (IllegalArgumentException e) {
            mensaje = e.getMessage();
            tipoAlerta = "warning";
        } catch (Exception e) {
            mensaje = "Error al procesar el platillo: " + e.getMessage();
            tipoAlerta = "danger";
        }
    }
%>
<%!
    private String leerTextoPart(Part part) throws IOException {
        if (part == null) return "";
        try (InputStream is = part.getInputStream();
             ByteArrayOutputStream baos = new ByteArrayOutputStream()) {
            byte[] buffer = new byte[1024];
            int leidos;
            while ((leidos = is.read(buffer)) != -1) {
                baos.write(buffer, 0, leidos);
            }
            return baos.toString("UTF-8").trim();
        }
    }

    private String escaparJs(String texto) {
        if (texto == null) return "";
        return texto.replace("\\", "\\\\")
                    .replace("'", "\\'")
                    .replace("\"", "&quot;")
                    .replace("\r", " ")
                    .replace("\n", " ");
    }
%>
<!DOCTYPE html>
<html lang="es">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>Administración - El Taco Feliz</title>
    <link href="https://cdn.jsdelivr.net/npm/bootstrap@5.3.0/dist/css/bootstrap.min.css" rel="stylesheet">
</head>
<body class="bg-light">

    <nav class="navbar navbar-dark bg-dark mb-4 shadow-sm">
        <div class="container">
            <span class="navbar-brand mb-0 h1">El Taco Feliz - Panel de Administración</span>
            <a href="index.jsp" class="btn btn-outline-warning btn-sm">Ver Menú Público</a>
        </div>
    </nav>

    <div class="container mb-5">
        <div class="d-flex justify-content-between align-items-center mb-4">
            <h2 class="mb-0">Gestión de Platillos</h2>
            <button type="button" class="btn btn-warning fw-bold shadow-sm" data-bs-toggle="modal" data-bs-target="#modalNuevoPlatillo">
                + Nuevo Platillo
            </button>
        </div>

        <% if (mensaje != null) { %>
            <div class="alert alert-<%= tipoAlerta %> alert-dismissible fade show" role="alert">
                <%= mensaje %>
                <button type="button" class="btn-close" data-bs-dismiss="alert" aria-label="Cerrar"></button>
            </div>
        <% } %>

        <div class="card shadow-sm">
            <div class="card-body table-responsive">
                <table class="table table-hover align-middle mb-0">
                    <thead class="table-dark">
                        <tr>
                            <th>Foto</th>
                            <th>Nombre</th>
                            <th>Categoría</th>
                            <th>Día</th>
                            <th>Precio</th>
                            <th>Estado</th>
                            <th>Acciones</th>
                        </tr>
                    </thead>
                    <tbody>
                        <%
                            Connection conLista = null;
                            Statement stmt = null;
                            ResultSet rs = null;
                            try {
                                conLista = Conexion.conectar();
                                if (conLista != null) {
                                    stmt = conLista.createStatement();
                                    rs = stmt.executeQuery("SELECT * FROM dbo.platillos ORDER BY id_platillo DESC");
                                    boolean hayRegistros = false;
                                    while (rs.next()) {
                                        hayRegistros = true;
                                        int idActual = rs.getInt("id_platillo");
                                        String nombreFila = rs.getString("nombre") != null ? rs.getString("nombre") : "";
                                        String ingFila = rs.getString("ingredientes") != null ? rs.getString("ingredientes") : "";
                                        String catFila = rs.getString("categoria") != null ? rs.getString("categoria") : "Tacos";
                                        String diaFila = rs.getString("dia_disponible") != null ? rs.getString("dia_disponible") : "Todos";
                                        double precioFila = rs.getDouble("precio");
                                        boolean estaAgotado = rs.getBoolean("estado_agotado");
                                        String fotoFila = rs.getString("url_foto") != null ? rs.getString("url_foto") : "";
                        %>
                                        <tr>
                                            <td>
                                                <% if (!fotoFila.trim().isEmpty()) { %>
                                                    <img src="<%= fotoFila %>" alt="<%= nombreFila %>" style="width: 56px; height: 56px; object-fit: cover;" class="rounded border">
                                                <% } else { %>
                                                    <span class="text-muted small">Sin foto</span>
                                                <% } %>
                                            </td>
                                            <td>
                                                <strong><%= nombreFila %></strong><br>
                                                <small class="text-muted"><%= ingFila %></small>
                                            </td>
                                            <td><%= catFila %></td>
                                            <td><%= diaFila %></td>
                                            <td class="fw-bold text-success">$<%= String.format(java.util.Locale.US, "%.2f", precioFila) %></td>
                                            <td>
                                                <% if (estaAgotado) { %>
                                                    <span class="badge bg-danger">Agotado</span>
                                                <% } else { %>
                                                    <span class="badge bg-success">Disponible</span>
                                                <% } %>
                                            </td>
                                            <td class="text-nowrap">
                                                <button type="button"
                                                        class="btn btn-sm btn-primary fw-semibold me-1"
                                                        onclick="abrirModalEditar(
                                                            <%= idActual %>,
                                                            '<%= escaparJs(nombreFila) %>',
                                                            '<%= escaparJs(ingFila) %>',
                                                            '<%= String.format(java.util.Locale.US, "%.2f", precioFila) %>',
                                                            '<%= escaparJs(catFila) %>',
                                                            '<%= escaparJs(diaFila) %>',
                                                            '<%= escaparJs(fotoFila) %>',
                                                            <%= estaAgotado %>
                                                        )">
                                                    Editar
                                                </button>

                                                <form method="post" action="admin.jsp" class="d-inline me-1">
                                                    <input type="hidden" name="accion" value="cambiar_estado">
                                                    <input type="hidden" name="id" value="<%= idActual %>">
                                                    <input type="hidden" name="estado_actual" value="<%= estaAgotado %>">
                                                    <% if (estaAgotado) { %>
                                                        <button type="submit" class="btn btn-sm btn-outline-success fw-semibold">
                                                            Marcar Disponible
                                                        </button>
                                                    <% } else { %>
                                                        <button type="submit" class="btn btn-sm btn-outline-danger fw-semibold">
                                                            Marcar Agotado
                                                        </button>
                                                    <% } %>
                                                </form>

                                                <form method="post" action="admin.jsp" class="d-inline" onsubmit="return confirm('¿Seguro que deseas eliminar &quot;<%= escaparJs(nombreFila) %>&quot;?');">
                                                    <input type="hidden" name="accion" value="eliminar_platillo">
                                                    <input type="hidden" name="id" value="<%= idActual %>">
                                                    <button type="submit" class="btn btn-sm btn-danger fw-semibold">
                                                        Eliminar
                                                    </button>
                                                </form>
                                            </td>
                                        </tr>
                        <%
                                    }
                                    if (!hayRegistros) {
                        %>
                                        <tr>
                                            <td colspan="7" class="text-center text-muted py-4">Aún no hay platillos registrados.</td>
                                        </tr>
                        <%
                                    }
                                }
                            } catch (Exception e) {
                        %>
                                <tr>
                                    <td colspan="7" class="text-danger">Error al cargar platillos: <%= e.getMessage() %></td>
                                </tr>
                        <%
                            } finally {
                                if (rs != null) try { rs.close(); } catch (SQLException ex) {}
                                if (stmt != null) try { stmt.close(); } catch (SQLException ex) {}
                                if (conLista != null) try { conLista.close(); } catch (SQLException ex) {}
                            }
                        %>
                    </tbody>
                </table>
            </div>
        </div>
    </div>

    <!-- MODAL PARA NUEVO PLATILLO CON FOTO -->
    <div class="modal fade" id="modalNuevoPlatillo" tabindex="-1" aria-labelledby="modalNuevoPlatilloLabel" aria-hidden="true">
        <div class="modal-dialog">
            <div class="modal-content">
                <form method="post" action="admin.jsp" enctype="multipart/form-data">
                    <input type="hidden" name="accion" value="guardar_platillo">
                    <input type="hidden" name="foto_actual" value="">
                    <div class="modal-header bg-dark text-white">
                        <h5 class="modal-title" id="modalNuevoPlatilloLabel">Registrar Nuevo Platillo</h5>
                        <button type="button" class="btn-close btn-close-white" data-bs-dismiss="modal" aria-label="Cerrar"></button>
                    </div>
                    <div class="modal-body">
                        <div class="mb-3">
                            <label for="nombre" class="form-label">Nombre del platillo *</label>
                            <input type="text" class="form-control" id="nombre" name="nombre" required placeholder="Ej. Taco de Chicharrón en Salsa Verde">
                        </div>
                        <div class="mb-3">
                            <label for="ingredientes" class="form-label">Ingredientes o descripción</label>
                            <textarea class="form-control" id="ingredientes" name="ingredientes" rows="2" placeholder="Ej. Chicharrón prensado, salsa verde, cilantro y cebolla"></textarea>
                        </div>
                        <div class="row">
                            <div class="col-md-6 mb-3">
                                <label for="precio" class="form-label">Precio *</label>
                                <input type="number" step="0.01" min="0" class="form-control" id="precio" name="precio" required placeholder="25.00">
                            </div>
                            <div class="col-md-6 mb-3">
                                <label for="categoria" class="form-label">Categoría *</label>
                                <input type="text" list="listaCategorias" class="form-control" id="categoria" name="categoria" required placeholder="Tacos">
                            </div>
                        </div>
                        <div class="mb-3">
                            <label for="dia_disponible" class="form-label">Día disponible *</label>
                            <select class="form-select" id="dia_disponible" name="dia_disponible" required>
                                <option value="Todos">Todos los días</option>
                                <option value="Lunes">Lunes</option>
                                <option value="Martes">Martes</option>
                                <option value="Miércoles">Miércoles</option>
                                <option value="Jueves">Jueves</option>
                                <option value="Viernes">Viernes</option>
                            </select>
                        </div>
                        <div class="mb-3">
                            <label for="foto_platillo" class="form-label">Fotografía del platillo</label>
                            <input type="file" class="form-control" id="foto_platillo" name="foto_platillo" accept="image/*">
                            <div class="form-text">Formatos permitidos: JPG, PNG, WEBP o GIF (máx. 5 MB).</div>
                            <div class="mt-2 d-none" id="contenedorPreview">
                                <img id="previewFoto" src="" alt="Vista previa" style="max-height: 140px;" class="rounded border">
                            </div>
                        </div>
                        <div class="form-check">
                            <input class="form-check-input" type="checkbox" id="estado_agotado" name="estado_agotado">
                            <label class="form-check-label" for="estado_agotado">
                                Marcar inicialmente como agotado
                            </label>
                        </div>
                    </div>
                    <div class="modal-footer">
                        <button type="button" class="btn btn-secondary" data-bs-dismiss="modal">Cancelar</button>
                        <button type="submit" class="btn btn-success fw-bold">Guardar en BD</button>
                    </div>
                </form>
            </div>
        </div>
    </div>

    <!-- MODAL PARA EDITAR PLATILLO -->
    <div class="modal fade" id="modalEditarPlatillo" tabindex="-1" aria-labelledby="modalEditarPlatilloLabel" aria-hidden="true">
        <div class="modal-dialog">
            <div class="modal-content">
                <form method="post" action="admin.jsp" enctype="multipart/form-data">
                    <input type="hidden" name="accion" value="editar_platillo">
                    <input type="hidden" id="edit_id_platillo" name="id_platillo" value="">
                    <input type="hidden" id="edit_foto_actual" name="foto_actual" value="">
                    <div class="modal-header bg-primary text-white">
                        <h5 class="modal-title" id="modalEditarPlatilloLabel">Modificar Platillo</h5>
                        <button type="button" class="btn-close btn-close-white" data-bs-dismiss="modal" aria-label="Cerrar"></button>
                    </div>
                    <div class="modal-body">
                        <div class="mb-3">
                            <label for="edit_nombre" class="form-label">Nombre del platillo *</label>
                            <input type="text" class="form-control" id="edit_nombre" name="nombre" required>
                        </div>
                        <div class="mb-3">
                            <label for="edit_ingredientes" class="form-label">Ingredientes o descripción</label>
                            <textarea class="form-control" id="edit_ingredientes" name="ingredientes" rows="2"></textarea>
                        </div>
                        <div class="row">
                            <div class="col-md-6 mb-3">
                                <label for="edit_precio" class="form-label">Precio *</label>
                                <input type="number" step="0.01" min="0" class="form-control" id="edit_precio" name="precio" required>
                            </div>
                            <div class="col-md-6 mb-3">
                                <label for="edit_categoria" class="form-label">Categoría *</label>
                                <input type="text" list="listaCategorias" class="form-control" id="edit_categoria" name="categoria" required>
                            </div>
                        </div>
                        <div class="mb-3">
                            <label for="edit_dia_disponible" class="form-label">Día disponible *</label>
                            <select class="form-select" id="edit_dia_disponible" name="dia_disponible" required>
                                <option value="Todos">Todos los días</option>
                                <option value="Lunes">Lunes</option>
                                <option value="Martes">Martes</option>
                                <option value="Miércoles">Miércoles</option>
                                <option value="Jueves">Jueves</option>
                                <option value="Viernes">Viernes</option>
                            </select>
                        </div>
                        <div class="mb-3">
                            <label for="edit_foto_platillo" class="form-label">Cambiar fotografía (opcional)</label>
                            <input type="file" class="form-control" id="edit_foto_platillo" name="foto_platillo" accept="image/*">
                            <div class="form-text">Si no eliges otra foto, se conserva la actual.</div>
                            <div class="mt-2" id="editContenedorPreview">
                                <img id="editPreviewFoto" src="" alt="Foto actual" style="max-height: 120px;" class="rounded border">
                            </div>
                        </div>
                        <div class="form-check">
                            <input class="form-check-input" type="checkbox" id="edit_estado_agotado" name="estado_agotado">
                            <label class="form-check-label" for="edit_estado_agotado">
                                Marcar como agotado
                            </label>
                        </div>
                    </div>
                    <div class="modal-footer">
                        <button type="button" class="btn btn-secondary" data-bs-dismiss="modal">Cancelar</button>
                        <button type="submit" class="btn btn-primary fw-bold">Guardar Cambios</button>
                    </div>
                </form>
            </div>
        </div>
    </div>

    <datalist id="listaCategorias">
        <option value="Tacos">
        <option value="Quesadillas">
        <option value="Chiles">
        <option value="Especialidades">
        <option value="Bebidas">
    </datalist>

    <script src="https://cdn.jsdelivr.net/npm/bootstrap@5.3.0/dist/js/bootstrap.bundle.min.js"></script>
    <script>
        const inputFoto = document.getElementById('foto_platillo');
        const contenedorPreview = document.getElementById('contenedorPreview');
        const previewFoto = document.getElementById('previewFoto');

        inputFoto.addEventListener('change', function () {
            const archivo = this.files[0];
            if (archivo) {
                const lector = new FileReader();
                lector.onload = function (evento) {
                    previewFoto.src = evento.target.result;
                    contenedorPreview.classList.remove('d-none');
                };
                lector.readAsDataURL(archivo);
            } else {
                previewFoto.src = '';
                contenedorPreview.classList.add('d-none');
            }
        });

        function abrirModalEditar(id, nombre, ingredientes, precio, categoria, dia, foto, agotado) {
            document.getElementById('edit_id_platillo').value = id;
            document.getElementById('edit_nombre').value = nombre;
            document.getElementById('edit_ingredientes').value = ingredientes;
            document.getElementById('edit_precio').value = precio;
            document.getElementById('edit_categoria').value = categoria;
            document.getElementById('edit_dia_disponible').value = dia;
            document.getElementById('edit_foto_actual').value = foto;
            document.getElementById('edit_estado_agotado').checked = Boolean(agotado);
            document.getElementById('edit_foto_platillo').value = '';

            const imgEdit = document.getElementById('editPreviewFoto');
            const divEdit = document.getElementById('editContenedorPreview');
            if (foto && foto.trim() !== '') {
                imgEdit.src = foto;
                divEdit.classList.remove('d-none');
            } else {
                imgEdit.src = '';
                divEdit.classList.add('d-none');
            }

            const modal = new bootstrap.Modal(document.getElementById('modalEditarPlatillo'));
            modal.show();
        }
    </script>
</body>
</html>