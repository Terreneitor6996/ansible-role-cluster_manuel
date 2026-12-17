# cluster_manuel

Rol de Ansible que despliega un cluster de 4 nodos Ubuntu Server:
LDAP, NFS + autofs, Slurm (colas herrera1 y herrera2) y Environment Modules.

Inventario: un grupo [servidor] (compute-0-0) y un grupo [clientes] (compute-0-1..3).
Las contraseñas por defecto son de laboratorio: cambialas en defaults/main.yml.

    ansible-galaxy role install Terreneitor6996.cluster_manuel
    cd ~/.ansible/roles/Terreneitor6996.cluster_manuel/tests
    ansible-playbook -i inventory cluster.yml
