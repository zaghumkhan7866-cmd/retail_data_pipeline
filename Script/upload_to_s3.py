import os
import boto3

# Programmatic credentials ke sath S3 client initialize karna
s3_client = boto3.client(
    's3',
    aws_access_key_id='accesskey',
    aws_secret_access_key='secret key',
    region_name='ap-southeast-2'
)

BUCKET_NAME = 'retail-data-pipeline-bucket-project'

# Local files aur unka S3 par date-partitioned raw path
files_to_upload = {
    'data/customers.csv': 'raw/customers/2026/01/10/customers.csv',
    'data/products.csv': 'raw/products/2026/01/10/products.csv',
    'data/sales.csv': 'raw/sales/2026/01/10/sales.csv'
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

