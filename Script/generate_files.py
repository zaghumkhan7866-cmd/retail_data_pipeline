import os

# 1. 'data' folder bananay ke liye
os.makedirs('data', exist_ok=True)

# 2. customers.csv file create karna
with open('data/customers.csv', 'w', encoding='utf-8') as f:
    f.write("customer_id,customer_name,country\n")
    f.write("C001,John,USA\n")
    f.write("C002,Sara,UK\n")
    f.write("C003,Ali,Pakistan\n")

# 3. products.csv file create karna
with open('data/products.csv', 'w', encoding='utf-8') as f:
    f.write("product_id,product_name,category,unit_price\n")
    f.write("P001,Shoes,Footwear,80\n")
    f.write("P002,T-Shirt,Clothing,25\n")
    f.write("P003,Backpack,Accessories,45\n")

# 4. sales.csv file create karna
with open('data/sales.csv', 'w', encoding='utf-8') as f:
    f.write("order_id,customer_id,product_id,quantity,order_date\n")
    f.write("01001,C001,P001,2,2026-01-10\n")
    f.write("01002,C002,P002,3,2026-01-11\n")
    f.write("01003,C003,P003,1,2026-01-12\n")

print("Tamam files aur 'data' folder kamyabi se ban gaye hain!")
