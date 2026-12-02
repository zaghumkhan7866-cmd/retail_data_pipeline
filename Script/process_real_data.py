import os
import boto3
import pandas as pd

print("1. Reading Online Retail.xlsx...")
df = pd.read_excel('Online Retail.xlsx', sheet_name='Online Retail')
print(f"Total rows loaded from Excel: {len(df)}")

# Local processed folder create karein
os.makedirs('data_real', exist_ok=True)

# 2. Customers Dimension Processing
print("Processing customers dimension...")
customers_df = df[['CustomerID', 'Country']].drop_duplicates().dropna(subset=['CustomerID'])
customers_df['CustomerID'] = customers_df['CustomerID'].astype(str).str.split('.').str[0]
customers_df.columns = ['customer_id', 'country']
customers_df['customer_name'] = 'Customer_' + customers_df['customer_id']
customers_df.to_csv('data_real/customers.csv', index=False)
print(f"Unique customers extracted: {len(customers_df)}")

# 3. Products Dimension Processing
print("Processing products dimension...")
products_df = df[['StockCode', 'Description', 'UnitPrice']].drop_duplicates(subset=['StockCode']).dropna(subset=['StockCode'])
products_df.columns = ['product_id', 'product_name', 'unit_price']
products_df['category'] = 'Retail General'
products_df.to_csv('data_real/products.csv', index=False)
print(f"Unique products extracted: {len(products_df)}")

# 4. Sales Fact Table Processing
print("Processing sales fact table...")
sales_df = df[['InvoiceNo', 'CustomerID', 'StockCode', 'Quantity', 'InvoiceDate']].dropna(subset=['InvoiceNo', 'StockCode', 'Quantity', 'InvoiceDate'])
sales_df['CustomerID'] = sales_df['CustomerID'].astype(str).str.split('.').str[0]
sales_df['CustomerID'] = sales_df['CustomerID'].replace('nan', 'UNKNOWN')
sales_df.columns = ['order_id', 'customer_id', 'product_id', 'quantity', 'order_date']
sales_df.to_csv('data_real/sales.csv', index=False)
print(f"Total sales transactions extracted: {len(sales_df)}")

print("Real data CSVs successfully generated locally!")

# 5. Uploading Real Data to Amazon S3
print("2. Uploading processed real data to Amazon S3...")

s3_client = boto3.client(
    's3',
    aws_access_key_id='accesskey',        
    aws_secret_access_key='secretkey',   
    region_name='ap-southeast-2'  
)

BUCKET_NAME = 'retail-data-pipeline-bucket-project'

files_to_upload = {
    'data_real/customers.csv': 'raw/customers/2026/01/10/customers.csv',
    'data_real/products.csv': 'raw/products/2026/01/10/products.csv',
    'data_real/sales.csv': 'raw/sales/2026/01/10/sales.csv'
}

for local_path, s3_path in files_to_upload.items():
    if os.path.exists(local_path):
        try:
            s3_client.upload_file(local_path, BUCKET_NAME, s3_path)
            print(f"Successfully uploaded: {local_path} -> s3://{BUCKET_NAME}/{s3_path}")
        except Exception as e:
            print(f"Error uploading {local_path}: {e}")
    else:
        print(f"Local file not found: {local_path}")

print("Tamam asal real data files kamyabi se S3 par upload ho chuki hain!")