<%@page import="java.sql.*"%>
<%@page import="com.tacofeliz.conexion.Conexion"%>
<%@page contentType="text/html" pageEncoding="UTF-8"%>
<%
    request.setCharacterEncoding("UTF-8");
    String diaSeleccionado = request.getParameter("dia");
    if (diaSeleccionado == null || diaSeleccionado.isEmpty()) {
        diaSeleccionado = "Lunes";
    }
%>
<!DOCTYPE html>
<html lang="es">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>Taquería El Taco Feliz - Menú Digital</title>
    <link href="https://cdn.jsdelivr.net/npm/bootstrap@5.3.0/dist/css/bootstrap.min.css" rel="stylesheet">
    <style>
        body { background-color: #f8f9fa; }
        .hero-header { background: linear-gradient(rgba(0,0,0,0.6), rgba(0,0,0,0.6)), url('images/logo_taco.jpeg'); background-size: cover; background-position: center; color: white; padding: 50px 0; }
        .card-img-top { height: 180px; object-fit: cover; }
        .badge-disponible { background-color: #198754; }
        .badge-agotado { background-color: #dc3545; }
        .section-title { border-left: 5px solid #ffc107; padding-left: 10px; margin-top: 30px; margin-bottom: 20px; color: #333; }
    </style>
</head>
<body>

    <header class="hero-header text-center mb-5">
        <div class="container">
            <h1 class="display-4 fw-bold">Taquería "El Taco Feliz"</h1>
            <p class="lead">¡Los mejores tacos de guisado de la ciudad!</p>
        </div>
    </header>

    <div class="container mb-5">
        <!-- TÍTULO DEL DÍA (SIN BOTÓN DE ADMIN PARA LOS CLIENTES) -->
        <div class="d-flex justify-content-between align-items-center mb-4">
            <h2>Menú del Día: <span class="text-primary"><%= diaSeleccionado %></span></h2>
        </div>

        <!-- BOTONES DE FILTRADO POR DÍA -->
        <div class="mb-4 d-flex flex-wrap gap-2">
            <a href="index.jsp?dia=Lunes" class="btn <%= diaSeleccionado.equals("Lunes") ? "btn-dark" : "btn-outline-dark" %>">Lunes</a>
            <a href="index.jsp?dia=Martes" class="btn <%= diaSeleccionado.equals("Martes") ? "btn-dark" : "btn-outline-dark" %>">Martes</a>
            <a href="index.jsp?dia=Miércoles" class="btn <%= diaSeleccionado.equals("Miércoles") ? "btn-dark" : "btn-outline-dark" %>">Miércoles</a>
            <a href="index.jsp?dia=Jueves" class="btn <%= diaSeleccionado.equals("Jueves") ? "btn-dark" : "btn-outline-dark" %>">Jueves</a>
            <a href="index.jsp?dia=Viernes" class="btn <%= diaSeleccionado.equals("Viernes") ? "btn-dark" : "btn-outline-dark" %>">Viernes</a>
        </div>

        <%
            Connection con = null;
            try {
                con = Conexion.conectar();
                if (con != null) {
                    // Arreglos con las categorías y sus respectivos títulos/iconos
                    String[] categorias = {"Tacos", "Quesadillas", "Chiles", "Especialidades", "Bebidas"};
                    String[] titulosCat = {"Tacos de Guisado", "Quesadillas", "Chiles Rellenos", "Especialidades", "Bebidas"};
                    
                    for (int i = 0; i < categorias.length; i++) {
                        String catActual = categorias[i];
                        String tituloActual = titulosCat[i];
        %>
                        <h3 class="section-title"><%= tituloActual %></h3>
                        <div class="row row-cols-1 row-cols-md-3 g-4 mb-4">
        <%
                        String query = "SELECT * FROM platillos WHERE (dia_disponible = ? OR dia_disponible = 'Todos') AND categoria = ?";
                        PreparedStatement pstmt = con.prepareStatement(query);
                        pstmt.setString(1, diaSeleccionado);
                        pstmt.setString(2, catActual);
                        ResultSet rs = pstmt.executeQuery();
                        
                        boolean hayItems = false;
                        while (rs.next()) {
                            hayItems = true;
                            String nombre = rs.getString("nombre");
                            String ingredientes = rs.getString("ingredientes");
                            String foto = rs.getString("url_foto");
                            double precio = rs.getDouble("precio");
                            boolean estaAgotado = rs.getBoolean("estado_agotado");
        %>
                            <div class="col">
                                <div class="card h-100 shadow-sm <%= estaAgotado ? "opacity-75" : "" %>">
                                    <img src="<%= (foto != null && !foto.isEmpty()) ? foto : "https://via.placeholder.com/300x200?text=Taco+Feliz" %>" class="card-img-top" alt="<%= nombre %>">
                                    <div class="card-body">
                                        <div class="d-flex justify-content-between align-items-start mb-2">
                                            <h5 class="card-title mb-0"><%= nombre %></h5>
                                            <span class="fs-5 fw-bold text-success">$<%= String.format("%.2f", precio) %></span>
                                        </div>
                                        <p class="card-text text-muted small"><%= ingredientes != null ? ingredientes : "" %></p>
                                    </div>
                                    <div class="card-footer bg-white border-top-0 d-flex justify-content-between align-items-center">
                                        <% if (estaAgotado) { %>
                                            <span class="badge badge-agotado p-2"> Agotado</span>
                                        <% } else { %>
                                            <span class="badge badge-disponible p-2"> Disponible</span>
                                        <% } %>
                                    </div>
                                </div>
                            </div>
        <%
                        }
                        rs.close();
                        pstmt.close();
                        
                        if (!hayItems) {
        %>
                            <div class="col-12">
                                <p class="text-muted fst-italic">No hay elementos disponibles en esta sección para este día.</p>
                            </div>
        <%
                        }
        %>
                        </div>
        <%
                    }
                } else {
        %>
                <div class="alert alert-danger" role="alert">Error al conectar con la base de datos.</div>
        <%
                }
            } catch (Exception e) {
        %>
                <div class="alert alert-warning" role="alert">Error de SQL: <%= e.getMessage() %></div>
        <%
            } finally {
                if (con != null) con.close();
            }
        %>
    </div>

    <footer class="bg-dark text-white text-center py-4 mt-auto">
        <div class="container">
            <p class="mb-1"><strong>El Taco Feliz</strong> - ¡El sabor que te alegra el día!</p>
            <p class="small text-muted mb-0">Escanea nuestro código QR en la sucursal para ver el menú actualizado en tiempo real.</p>
        </div>
    </footer>

</body>
</html>