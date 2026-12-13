import streamlit as st
import mysql.connector
from mysql.connector import Error
import pandas as pd
from datetime import datetime, timedelta


st.set_page_config(page_title="SOHA Parts - B2B Logistics & ERP", layout="wide")

DB_CONFIG = {
    "host": "localhost",
    "user": "root",
    "password": "12345678",
    "database": "soha_parts",
    "charset": "utf8mb4",
    "autocommit": True
}

def get_connection():
    return mysql.connector.connect(**DB_CONFIG)

def tr_to_ascii(text):
    """Converts Turkish special characters to ASCII to prevent display/encoding issues"""
    if not isinstance(text, str):
        return text
    mapping = str.maketrans("ıİğĞüÜşŞöÖçÇ", "iIgGuUsSoOcC")
    return text.translate(mapping)

def clean_df(df: pd.DataFrame) -> pd.DataFrame:
    """Normalizes string columns inside a DataFrame to clean ASCII"""
    for col in df.select_dtypes(include=["object"]).columns:
        df[col] = df[col].apply(tr_to_ascii)
    return df

def handle_mysql_error(err: Error):
    """Lab 3 Specification: Catch MySQL 1062, 1451/1452, CHECK, and Trigger Errors"""
    if err.errno == 1062:
        st.error(f"🚫 **Duplicate Entry Error (MySQL Error 1062):** This unique value (VIN, Part Number, or Waybill) already exists in the system! ({err.msg})")
    elif err.errno in (1451, 1452):
        st.error(f"🔗 **Referential Integrity Constraint (MySQL Error {err.errno} - ON DELETE RESTRICT):** This record is referenced by other tables (Orders, Waybills, or Inventories) and cannot be deleted or modified! ({err.msg})")
    elif err.sqlstate == "45000":
        st.error(f"⚖️ **Business Rule / Trigger Violation (SQLSTATE 45000):** {err.msg}")
    elif err.errno == 3819:
        st.error(f"🛡️ **Data Validation Constraint (MySQL CHECK Constraint 3819):** Input value violates format or range rules (e.g., 17-char ISO VIN / stock >= 0)! ({err.msg})")
    else:
        st.error(f"⚠️ **Database Error (Code {err.errno}):** {err.msg}")


st.title("🚗 SOHA Parts: Smart Automotive Logistics & Compatibility Engine")
st.caption("Live MySQL 8.0 (InnoDB) Enterprise Application")

tab1, tab2, tab3, tab4 = st.tabs([
    "📊 1. Live Analytics & Dashboard",
    "🔍 2. VIN Fitment Search & Cart Lock",
    "⚙️ 3. Add, Update, Delete & Read Catalog",
    "🧾 4. Shipping Waybills & Audit Log"
])


with tab1:
    st.subheader("Live Financial & Inventory Overview (`v_waybill_totals` VIEW)")
    try:
        conn = get_connection()
        
        df_totals = pd.read_sql("SELECT * FROM v_waybill_totals", conn)
        df_parts = pd.read_sql("SELECT COUNT(*) AS cnt FROM Parts", conn)
        df_stock = pd.read_sql("SELECT SUM(quantity) AS total_qty FROM Inventories", conn)
        
        col1, col2, col3, col4 = st.columns(4)
        col1.metric("Total Catalog Parts", int(df_parts["cnt"][0]))
        col2.metric("Total Physical Stock", int(df_stock["total_qty"][0] or 0))
        col3.metric("Waybill Subtotal (Excl. VAT)", f"TL {df_totals['subtotal'].sum():,.2f}")
        col4.metric("Grand Revenue (Incl. VAT)", f"TL {df_totals['grand_total'].sum():,.2f}")

        st.divider()
        c_left, c_right = st.columns(2)
        with c_left:
            st.markdown("**Stock Distribution by Category**")
            df_cat = clean_df(pd.read_sql("""
                SELECT p.category AS Category, SUM(i.quantity) AS Stock_Quantity
                FROM Parts p JOIN Inventories i ON p.part_id = i.part_id
                GROUP BY p.category
            """, conn))
            st.bar_chart(df_cat.set_index("Category"))

        with c_right:
            st.markdown("**Dynamic Waybill Totals (`v_waybill_totals` - BR-08)**")
            df_wb_view = clean_df(pd.read_sql("""
                SELECT w.waybill_no AS Waybill_No, c.company_name AS Customer_Name, 
                       vt.subtotal AS Subtotal, vt.vat_total AS VAT_Total, vt.grand_total AS Grand_Total
                FROM Waybills w
                JOIN Orders o ON w.order_id = o.order_id
                JOIN Customers c ON o.customer_id = c.customer_id
                JOIN v_waybill_totals vt ON w.waybill_id = vt.waybill_id
            """, conn))
            st.dataframe(df_wb_view, use_container_width=True)
        conn.close()
    except Error as e:
        handle_mysql_error(e)


with tab2:
    st.subheader("Vehicle Identification Number (VIN) Part Compatibility Lookup")
    try:
        conn = get_connection()
        vehicles = clean_df(pd.read_sql("SELECT vehicle_id, vin, make, model, engine_code FROM Vehicles", conn))
        selected_vin = st.selectbox(
            "Select Vehicle (Filter by VIN):",
            vehicles["vin"].tolist(),
            format_func=lambda v: f"{v} -- {vehicles[vehicles['vin']==v]['make'].values[0]} {vehicles[vehicles['vin']==v]['model'].values[0]} ({vehicles[vehicles['vin']==v]['engine_code'].values[0]})"
        )

        query_fitment = """
            SELECT p.part_id, p.part_number, p.part_name, p.category, p.unit_price,
                   GROUP_CONCAT(DISTINCT CONCAT(ocr.brand_name, ': ', ocr.oem_number) SEPARATOR ', ') AS oem_references,
                   i.inventory_id, i.warehouse_code, i.shelf_location,
                   i.quantity AS physical_stock,
                   COALESCE((
                       SELECT SUM(sr.reserved_qty)
                       FROM Stock_Reservations sr
                       WHERE sr.inventory_id = i.inventory_id
                         AND sr.status = 'ACTIVE'
                         AND sr.expires_at > NOW()
                   ), 0) AS locked_qty,
                   (i.quantity - COALESCE((
                       SELECT SUM(sr.reserved_qty)
                       FROM Stock_Reservations sr
                       WHERE sr.inventory_id = i.inventory_id
                         AND sr.status = 'ACTIVE'
                         AND sr.expires_at > NOW()
                   ), 0)) AS available_stock
            FROM Vehicles v
            JOIN Vehicle_Part_Compatibility vpc ON v.vehicle_id = vpc.vehicle_id
            JOIN Parts p ON vpc.part_id = p.part_id
            LEFT JOIN OEM_Cross_References ocr ON p.part_id = ocr.part_id
            LEFT JOIN Inventories i ON p.part_id = i.part_id
            WHERE v.vin = %s
            GROUP BY p.part_id, p.part_number, p.part_name, p.category, p.unit_price,
                     i.inventory_id, i.warehouse_code, i.shelf_location, i.quantity
        """
        df_fit = clean_df(pd.read_sql(query_fitment, conn, params=(selected_vin,)))
        st.dataframe(df_fit, use_container_width=True)

        st.divider()
        st.markdown("### 🛒 15-Minute Temporary Stock Reservation (BR-03 & InnoDB `FOR UPDATE`)")
        customers = clean_df(pd.read_sql("SELECT customer_id, company_name FROM Customers", conn))
        
        with st.form("reserve_form"):
            r_col1, r_col2, r_col3 = st.columns(3)
            cust_id = r_col1.selectbox(
                "B2B Customer:",
                customers["customer_id"].tolist(),
                format_func=lambda cid: customers[customers["customer_id"]==cid]["company_name"].values[0]
            )
            inv_options = df_fit.dropna(subset=["inventory_id"])
            inv_id = r_col2.selectbox(
                "Compatible Part (Net Sellable Stock):",
                inv_options["inventory_id"].astype(int).tolist() if not inv_options.empty else [],
                format_func=lambda iid: f"{inv_options[inv_options['inventory_id']==iid]['part_name'].values[0]} (Available: {int(inv_options[inv_options['inventory_id']==iid]['available_stock'].values[0])} / Physical: {int(inv_options[inv_options['inventory_id']==iid]['physical_stock'].values[0])})"
            )
            req_qty = r_col3.number_input("Reserve Quantity:", min_value=1, max_value=50, value=1)
            submit_res = st.form_submit_button("🔒 Lock Stock for 15 Minutes (FOR UPDATE)")

            if submit_res and inv_id:
                cur = conn.cursor()
                try:
                    conn.start_transaction()
                    cur.execute("SELECT quantity FROM Inventories WHERE inventory_id = %s FOR UPDATE", (int(inv_id),))
                    row = cur.fetchone()
                    
                    cur.execute("""
                        SELECT COALESCE(SUM(reserved_qty), 0)
                        FROM Stock_Reservations
                        WHERE inventory_id = %s AND status = 'ACTIVE' AND expires_at > NOW()
                    """, (int(inv_id),))
                    already_locked = cur.fetchone()[0]
                    
                    net_available = (row[0] - already_locked) if row else 0

                    if net_available >= req_qty:
                        expires = datetime.now() + timedelta(minutes=15)
                        cur.execute("""
                            INSERT INTO Stock_Reservations (inventory_id, customer_id, reserved_qty, expires_at, status)
                            VALUES (%s, %s, %s, %s, 'ACTIVE')
                        """, (int(inv_id), int(cust_id), int(req_qty), expires))
                        conn.commit()
                        st.success(f"✅ {req_qty} unit(s) locked for 15 minutes! Remaining sellable stock: {net_available - req_qty}")
                        st.rerun()
                    else:
                        conn.rollback()
                        st.error(f"❌ Insufficient sellable stock! Physical: {row[0]}, Locked: {already_locked}, Available: {net_available}. Transaction rolled back (ROLLBACK).")
                except Error as e:
                    conn.rollback()
                    handle_mysql_error(e)
                finally:
                    cur.close()

        st.markdown("**Active Cart Locks (`Stock_Reservations` Table)**")
        df_res_list = clean_df(pd.read_sql("""
            SELECT sr.reservation_id, c.company_name AS Customer, p.part_name AS Part,
                   sr.reserved_qty AS Locked_Qty, sr.reserved_at AS Reserved_At,
                   sr.expires_at AS Expires_At, sr.status AS Status
            FROM Stock_Reservations sr
            JOIN Customers c ON sr.customer_id = c.customer_id
            JOIN Inventories i ON sr.inventory_id = i.inventory_id
            JOIN Parts p ON i.part_id = p.part_id
            ORDER BY sr.reservation_id DESC
        """, conn))
        st.dataframe(df_res_list, use_container_width=True)
        conn.close()
    except Error as e:
        handle_mysql_error(e)


with tab3:
    st.subheader("Catalog Management (CREATE / READ / UPDATE / DELETE) & Constraint Tests")
    try:
        conn = get_connection()
        c1, c2 = st.columns(2)

        with c1:
            st.markdown("#### ➕ Add New Spare Part (CREATE)")
            with st.form("create_part_form"):
                p_num = st.text_input("Part Number (UNIQUE - e.g., enter SP-BRK-001 to test Error 1062):", "SP-NEW-999")
                p_name = st.text_input("Part Name:", "Oxygen (Lambda) Sensor")
                p_cat = st.selectbox("Category:", [
                    "Motor & Sogutma", 
                    "Fren Sistemi", 
                    "Filtre Grubu", 
                    "Atesleme & Elektrik", 
                    "Suspansiyon", 
                    "Aktarma Organlari", 
                    "Kaporta & Dis Aksam"
                ])
                p_price = st.number_input("Unit Price (TL):", value=1950.00)
                if st.form_submit_button("Save Part"):
                    cur = conn.cursor()
                    try:
                        cur.execute(
                            "INSERT INTO Parts (part_number, part_name, category, unit_price) VALUES (%s, %s, %s, %s)",
                            (p_num, p_name, p_cat, p_price)
                        )
                        conn.commit()
                        st.success(f"✅ '{p_name}' ({p_num}) successfully added!")
                        st.rerun()
                    except Error as e:
                        conn.rollback()
                        handle_mysql_error(e)
                    finally:
                        cur.close()

        with c2:
            st.markdown("#### ✏️ Update Price (UPDATE) & 🗑️ Delete Part (DELETE)")
            df_all_parts = clean_df(pd.read_sql("SELECT part_id, part_number, part_name, unit_price FROM Parts", conn))
            sel_part_id = st.selectbox(
                "Select Part:",
                df_all_parts["part_id"].tolist(),
                format_func=lambda pid: f"{df_all_parts[df_all_parts['part_id']==pid]['part_number'].values[0]} - {df_all_parts[df_all_parts['part_id']==pid]['part_name'].values[0]}"
            )
            new_price = st.number_input("New Unit Price (TL):", min_value=0.0, value=1500.0)
            
            b_col1, b_col2 = st.columns(2)
            if b_col1.button("💾 Update Price (UPDATE)"):
                cur = conn.cursor()
                try:
                    cur.execute("UPDATE Parts SET unit_price = %s WHERE part_id = %s", (new_price, int(sel_part_id)))
                    conn.commit()
                    st.success("✅ Price updated successfully!")
                    st.rerun()
                except Error as e:
                    conn.rollback()
                    handle_mysql_error(e)
                finally:
                    cur.close()

            if b_col2.button("🗑️ Delete Part (DELETE - 1451 Test)"):
                cur = conn.cursor()
                try:
                    cur.execute("DELETE FROM Parts WHERE part_id = %s", (int(sel_part_id),))
                    conn.commit()
                    st.success("✅ Unreferenced part deleted successfully!")
                    st.rerun()
                except Error as e:
                    conn.rollback()
                    handle_mysql_error(e)
                finally:
                    cur.close()

        st.divider()
        st.markdown("**Live Parts Catalog (READ)**")
        st.dataframe(clean_df(pd.read_sql("SELECT * FROM Parts ORDER BY part_id DESC", conn)), use_container_width=True)
        conn.close()
    except Error as e:
        handle_mysql_error(e)


with tab4:
    st.subheader("Official Shipping Waybill Operations (BR-04, BR-05, BR-07, BR-09)")
    try:
        conn = get_connection()
        col_w1, col_w2 = st.columns(2)

        with col_w1:
            st.markdown("#### 🚚 Issue New Shipping Waybill (`usp_issue_waybill`)")
            df_orders = clean_df(pd.read_sql("SELECT order_id, order_number, status FROM Orders", conn))
            with st.form("issue_wb_form"):
                ord_id = st.selectbox(
                    "Select Order (Selecting an already issued order triggers BR-04 / Error 1062):",
                    df_orders["order_id"].tolist(),
                    format_func=lambda oid: f"{df_orders[df_orders['order_id']==oid]['order_number'].values[0]} [{df_orders[df_orders['order_id']==oid]['status'].values[0]}]"
                )
                vkn = st.text_input("Carrier Company Tax ID / VKN (10 Digits - No Driver TCKN per KVKK):", "1122334455")
                plate = st.text_input("Vehicle License Plate:", "34 SOHA 26")
                if st.form_submit_button("📄 Issue Gapless Waybill"):
                    cur = conn.cursor()
                    try:
                        cur.callproc("usp_issue_waybill", (int(ord_id), vkn, plate))
                        conn.commit()
                        st.success("✅ Official Shipping Waybill issued with gapless sequential number!")
                        st.rerun()
                    except Error as e:
                        conn.rollback()
                        handle_mysql_error(e)
                    finally:
                        cur.close()

        with col_w2:
            st.markdown("#### 🚫 Waybill Deletion Test (BR-09 Trigger Protection)")
            df_wbs = clean_df(pd.read_sql("SELECT waybill_id, waybill_no, carrier_vkn, plate_number FROM Waybills", conn))
            del_wb_id = st.selectbox(
                "Select Waybill to Attempt Deletion:",
                df_wbs["waybill_id"].tolist(),
                format_func=lambda wid: f"{df_wbs[df_wbs['waybill_id']==wid]['waybill_no'].values[0]} ({df_wbs[df_wbs['waybill_id']==wid]['plate_number'].values[0]})"
            )
            if st.button("🗑️ Attempt to Delete Selected Waybill"):
                cur = conn.cursor()
                try:
                    cur.execute("DELETE FROM Waybills WHERE waybill_id = %s", (int(del_wb_id),))
                    conn.commit()
                except Error as e:
                    conn.rollback()
                    handle_mysql_error(e)
                finally:
                    cur.close()

        st.divider()
        st.markdown("**Audit & Stock Movements Ledger (`Stock_Movements` - BR-10)**")
        st.dataframe(clean_df(pd.read_sql("SELECT * FROM Stock_Movements ORDER BY movement_id DESC", conn)), use_container_width=True)
        conn.close()
    except Error as e:
        handle_mysql_error(e)