package com.tacofeliz.conexion;

import java.sql.Connection;
import java.sql.DriverManager;
import java.sql.SQLException;

public class Conexion {

    public static Connection conectar() {
        Connection con = null;
        try {
            Class.forName("com.microsoft.sqlserver.jdbc.SQLServerDriver");

            String host = System.getenv("DB_HOST") != null ? System.getenv("DB_HOST") : "localhost";
            String port = System.getenv("DB_PORT") != null ? System.getenv("DB_PORT") : "1433";
            String dbName = System.getenv("DB_NAME") != null ? System.getenv("DB_NAME") : "db_taco_feliz";
            String user = System.getenv("DB_USER") != null ? System.getenv("DB_USER") : "sa";
            String password = System.getenv("DB_PASSWORD") != null ? System.getenv("DB_PASSWORD") : "1234";

            String url = "jdbc:sqlserver://" + host + ":" + port
                    + ";databaseName=" + dbName
                    + ";encrypt=true;trustServerCertificate=true;";

            con = DriverManager.getConnection(url, user, password);
            System.out.println("¡Conexión exitosa a la base de datos de El Taco Feliz!");
        } catch (ClassNotFoundException | SQLException e) {
            System.out.println("Error de conexión: " + e.getMessage());
        }
        return con;
    }
}